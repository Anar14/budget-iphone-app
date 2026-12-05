/* Qəpik-quruş: Google sign-in and cloud sync.
   Firebase Authentication and Cloud Firestore through their REST APIs (no SDK, no build step).
   The app keeps working from localStorage; this file copies changes to and from the cloud.

   Cloud layout, shared with the iPhone app (see docs/CLOUD-SYNC.md):
     users/{uid}/items/{cid}  fields: k (kind), d (JSON text of the record), u (client ms), x (deleted), at (server time)
   Money is in qəpik (whole numbers). References between records use cids. */
window.QQSync = function (host) {
'use strict';
const CFG = window.QQ_FIREBASE || {};
const ON = !!(CFG.apiKey && CFG.projectId && CFG.webClientId);
const OWNER_KEY = 'qepik-qurus-data-owner', AUTH_KEY = 'qepik-qurus-auth-v1', SYNC_KEY = 'qepik-qurus-sync-v1', PEND_KEY = 'qepik-qurus-auth-pending', RET_KEY = 'qepik-qurus-auth-return';
const EMU = CFG.emulator; // only for local tests: { auth: 'http://127.0.0.1:9099', firestore: 'http://127.0.0.1:8080' }
const IDT = (EMU ? EMU.auth + '/' : 'https://') + 'identitytoolkit.googleapis.com/v1/';
const STK = (EMU ? EMU.auth + '/' : 'https://') + 'securetoken.googleapis.com/v1/token';
const FS = (EMU ? EMU.firestore : 'https://firestore.googleapis.com') + '/v1/';
const DB = `projects/${CFG.projectId}/databases/(default)/documents`;

/* ---------- words ---------- */
Object.assign(host.D, {
syncTitle:['Sync with Google','Google ilə sinxronizasiya','Синхронизация через Google'],
syncHint:['Sign in with Gmail to keep your history safe online and see the same data on your iPhone and other computers. Without signing in, everything stays only on this device.','Gmail ilə daxil ol: tarixçən onlayn qorunsun, eyni məlumatlar iPhone-da və başqa kompüterlərdə görünsün. Daxil olmasan, hər şey yalnız bu cihazda qalır.','Войдите через Gmail, чтобы история хранилась в облаке и одни и те же данные были на iPhone и других компьютерах. Без входа всё остаётся только на этом устройстве.'],
signIn:['Sign in with Google','Google ilə daxil ol','Войти через Google'],
signedAs:['Signed in as {e}','Hesab: {e}','Вы вошли как {e}'],
signOut:['Sign out','Çıxış','Выйти'],
signOutAsk:['Sign out? Your data stays on this device; it just stops syncing.','Çıxılsın? Məlumatların bu cihazda qalır, sadəcə sinxronizasiya dayanır.','Выйти? Данные останутся на этом устройстве, просто перестанут синхронизироваться.'],
syncNow:['Sync now','İndi sinxronlaşdır','Синхронизировать'],
syncedAt:['Synced at {d}','Sinxronlaşdı: {d}','Синхронизировано в {d}'],
syncing:['Syncing…','Sinxronlaşır…','Синхронизация…'],
syncOffline:['Offline. Changes will sync when you are back online.','İnternet yoxdur. Dəyişikliklər qoşulanda sinxronlaşacaq.','Нет сети. Изменения синхронизируются, когда появится интернет.'],
syncErr:['Could not sync: {e}','Sinxronlaşmadı: {e}','Не удалось синхронизировать: {e}'],
signInErr:['Sign-in did not finish. Please try again.','Giriş tamamlanmadı. Yenidən cəhd et.','Вход не завершён. Попробуйте ещё раз.'],
signedInT:['Signed in. Your data is synced.','Daxil oldun. Məlumatların sinxronlaşdı.','Вы вошли. Данные синхронизированы.'],
mergedT:['Signed in. {n} items from this device were added to your account.','Daxil oldun. Bu cihazdan {n} qeyd hesabına əlavə olundu.','Вы вошли. С этого устройства в аккаунт добавлено записей: {n}.'],
dataHintSync:['Saved on this device and in your Google account, so it is safe even if you lose this device.','Bu cihazda və Google hesabında saxlanılır, cihazı itirsən belə qorunur.','Хранится на этом устройстве и в вашем аккаунте Google, поэтому не потеряется вместе с устройством.'],
restoredCloud:['Signed in. Your data was loaded from your account.','Daxil oldun. Məlumatların hesabından yükləndi.','Вы вошли. Данные загружены из аккаунта.'],
sampleNoSync:['Sample data is not synced. Start your own budget to sync it.','Nümunə məlumatlar sinxronlaşmır. Sinxronizasiya üçün öz büdcəni başlat.','Пример не синхронизируется. Начните свой бюджет, чтобы синхронизировать.'],
signInAgain:['Please sign in again.','Yenidən daxil ol.','Войдите снова.'],
joinTitle:['This account already has data','Bu hesabda artıq məlumat var','В этом аккаунте уже есть данные'],
joinText:["If you continue, the data on this device will be deleted and replaced with your account's data.","Davam etsən, bu cihazdakı məlumatlar silinəcək və yerinə hesabındakı məlumatlar gələcək.","Если продолжить, данные на этом устройстве удалятся и вместо них появятся данные вашего аккаунта."],
joinOther:["This device has data from a different Google account. If you continue, it will be deleted and replaced with this account's data.","Bu cihazda başqa Google hesabının məlumatları var. Davam etsən, onlar silinəcək və yerinə bu hesabın məlumatları gələcək.","На этом устройстве данные другого аккаунта Google. Если продолжить, они удалятся и вместо них появятся данные этого аккаунта."],
useAccount:["Continue","Davam et","Продолжить"],
useAccountHint:["Your account's data will be shown on this device.","Bu cihazda hesabındakı məlumatlar görünəcək.","На этом устройстве будут данные вашего аккаунта."],
joinCancel:["Cancel","Ləğv et","Отмена"],
syncWaiting:['Waiting for your choice. Nothing is synced yet.','Seçimini gözləyir. Hələ heç nə sinxronlaşmayıb.','Ждёт вашего выбора. Пока ничего не синхронизировано.'],
cloudEmpty:['Nothing is saved in your account yet.','Hesabında hələ heç nə saxlanmayıb.','В аккаунте пока ничего нет.'],
});
const t = host.t;

/* ---------- small helpers ---------- */
const load = k => { try { return JSON.parse(localStorage.getItem(k)); } catch (e) { return null; } };
const save = (k, v) => { try { if (v == null) localStorage.removeItem(k); else localStorage.setItem(k, JSON.stringify(v)); } catch (e) {} };
const rnd = () => { const a = new Uint8Array(16); crypto.getRandomValues(a); return Array.from(a, b => b.toString(16).padStart(2, '0')).join(''); };
const uuid = () => crypto.randomUUID ? crypto.randomUUID() : rnd().replace(/(.{8})(.{4})(.{4})(.{4})(.{12})/, '$1-$2-$3-$4-$5');
const rid = p => p + uuid().toLowerCase();
const M = n => Math.round((+n || 0) * 100); // AZN → qəpik
const A = n => Math.round(+n || 0) / 100;   // qəpik → AZN
const pad = n => String(n).padStart(2, '0');
function canon(v) {
  if (Array.isArray(v)) return '[' + v.map(canon).join(',') + ']';
  if (v && typeof v === 'object') return '{' + Object.keys(v).filter(k => v[k] !== undefined).sort().map(k => JSON.stringify(k) + ':' + canon(v[k])).join(',') + '}';
  return JSON.stringify(v === undefined ? null : v);
}
function hash(s) { // cyrb53
  let h1 = 0xdeadbeef, h2 = 0x41c6ce57;
  for (let i = 0; i < s.length; i++) { const c = s.charCodeAt(i); h1 = Math.imul(h1 ^ c, 2654435761); h2 = Math.imul(h2 ^ c, 1597334677); }
  h1 = Math.imul(h1 ^ (h1 >>> 16), 2246822507) ^ Math.imul(h2 ^ (h2 >>> 13), 3266489909);
  h2 = Math.imul(h2 ^ (h2 >>> 16), 2246822507) ^ Math.imul(h1 ^ (h1 >>> 13), 3266489909);
  return (4294967296 * (2097151 & h2) + (h1 >>> 0)).toString(36);
}
const recHash = r => r.k + ':' + hash(canon(r.d));
const extra = (d, known) => { const o = {}; let any = false; for (const k in d) if (!known.includes(k)) { o[k] = d[k]; any = true; } return any ? o : undefined; };

/* ---------- mapping between the website's data and the shared records ---------- */
const WEB2KEY = { transport: 'publicTransport', subs: 'subscriptions', fun: 'entertainment', edu: 'education', fees: 'bankFees', giftsIn: 'giftsReceived', otherIn: 'otherIncome' };
const BASE_IDS = host.BASE_CATS.map(c => c.id);
const keyOf = webId => WEB2KEY[webId] || webId;
const webIdOfKey = key => BASE_IDS.find(id => keyOf(id) === key);
const phIcon = ic => ic && String(ic).startsWith('ph-') ? String(ic) : 'ph-tag'; // both apps use the same Phosphor icon ids
const SRC_OUT = { man: 'manual', ap: 'applePay', sp: 'spendee' }, SRC_IN = { manual: 'man', applePay: 'ap', spendee: 'sp' };
const TYPE_OUT = { exp: 'expense', inc: 'income', tr: 'transfer' }, TYPE_IN = { expense: 'exp', income: 'inc', transfer: 'tr' };
const KNOWN = {
  wallet: ['name', 'kind', 'open', 'hidden', 'order'],
  category: ['key', 'name', 'inc', 'color', 'hidden', 'order', 'limit'],
  entry: ['date', 'time', 'type', 'amount', 'wallet', 'to', 'category', 'cur', 'orig', 'settle', 'friend', 'source', 'split', 'guessed'],
  subscription: ['name', 'amount', 'cur', 'day', 'wallet', 'category', 'paid'],
  goal: ['name', 'target', 'saved', 'archived'],
};
const ORDER = { settings: 0, wallet: 1, category: 2, rules: 3, goal: 4, subscription: 5, entry: 6 };
const catCid = c => c.cid || (c.cid = BASE_IDS.includes(c.id) ? 'c-' + keyOf(c.id) : rid('c-'));
const monthAdd = (ym, n) => { const [y, m] = ym.split('-').map(Number); const d = new Date(y, m - 1 + n, 1); return d.getFullYear() + '-' + pad(d.getMonth() + 1); };
const dim = ym => { const [y, m] = ym.split('-').map(Number); return new Date(y, m, 0).getDate(); };
const dueIn = (ym, day) => ym + '-' + pad(Math.min(day || 1, dim(ym)));

/** Every record of the website's state, keyed by cid. Gives new records a cid (and says so). */
function records(S) {
  const out = new Map(); let added = false;
  const cid = (x, p) => x.cid || (added = true, x.cid = rid(p));
  const wc = id => { if (id == null) return null; const w = S.wallets.find(x => x.id === id); return w ? cid(w, 'w-') : id; };
  const cc = id => { if (id == null) return null; const c = S.cats.find(x => x.id === id); if (c) { if (!c.cid) added = true; return catCid(c); } return BASE_IDS.includes(id) ? 'c-' + keyOf(id) : id; };
  const put = (id, k, d) => out.set(id, { k, d });
  S.wallets.forEach((w, i) => put(cid(w, 'w-'), 'wallet', Object.assign({}, w._x, { name: w.name || '', kind: w.kind === 'cash' ? 'cash' : 'card', open: M(w.open), hidden: !!w.hidden, order: i })));
  S.cats.forEach((c, i) => {
    const lim = S.limits.find(l => l.cat === c.id), base = BASE_IDS.includes(c.id), x = c._x || {};
    put(cc(c.id), 'category', Object.assign({}, x, { key: base ? keyOf(c.id) : null, name: c.name || '', inc: !!c.inc, icon: phIcon(c.ic), color: String(c.col || '#7A7274').replace('#', '').toUpperCase(), hidden: !!c.hidden, order: i, limit: lim ? M(lim.amt) : null }));
  });
  for (const x of S.tx) {
    // The website shows the place (merchant) as the title, with the note and tags in their own fields.
    const e = x._x || {}, note = x.note || '', memo = x.memo || '';
    const mn = x._x && !e.merchant && note === (e.note || '') && !memo ? { merchant: '', note: e.note || '' } : { merchant: note, note: memo };
    mn.tags = x.tags || ''; mn.check = !!x.est;
    const fx = x.cur && x.cur !== 'AZN' && x.orig != null;
    put(cid(x, 'e-'), 'entry', Object.assign({}, e, mn, { date: x.d, time: x.t || '12:00', type: TYPE_OUT[x.type] || 'expense', amount: M(x.amt), wallet: wc(x.w), to: x.type === 'tr' ? wc(x.to) : null, category: x.type === 'tr' ? null : cc(x.cat), cur: fx ? x.cur : 'AZN', orig: fx ? M(x.orig) : null, settle: !!x.settle, friend: x.settle ? (x.friend || '') : '', source: SRC_OUT[x.src] || x.src || 'manual',
      // Split with friends, in qəpik like the iPhone: { paid: 3000, f: [{ n: 'Rashad', a: 1000, s: 'o' }] }. Only split entries carry it.
      split: x.type === 'exp' && x.split ? { paid: M(x.split.paid), f: x.split.f.map(f => ({ n: f.n || '', a: M(f.a), s: f.s })) } : undefined,
      // Placed by the iPhone from its shop list and not checked yet. Only those entries carry the key.
      guessed: x.guess ? true : undefined }));
  }
  const YM = host.today().slice(0, 7);
  for (const s of S.subs) {
    const e = s._x || {}, paid = s.paid || {}, pj = JSON.stringify(paid);
    let next = e.next || null, last = e.last || null;
    if (!s._x || s._paid0 !== pj) {
      next = dueIn(paid[YM] ? monthAdd(YM, 1) : YM, s.day);
      last = Object.values(paid).sort().pop() || null;
    }
    put(cid(s, 's-'), 'subscription', Object.assign({ active: true }, e, { name: s.name || '', amount: M(s.price), cur: s.cur || 'AZN', day: +s.day || 1, wallet: wc(s.w), category: cc(s.cat || 'subs'), paid, next, last }));
  }
  for (const g of S.goals) put(cid(g, 'g-'), 'goal', Object.assign({}, g._x, { name: g.name || '', target: M(g.target), saved: M(g.saved), archived: !!g.archived }));
  // "Always ask me" shops ('?') travel as a list; the key is left out when there are none.
  const rules = {}, ask = []; for (const k in S.rules) { if (S.rules[k] === '?') ask.push(k); else rules[k] = cc(S.rules[k]); }
  put('rules', 'rules', ask.length ? { map: rules, ask: ask.sort() } : { map: rules });
  put('settings', 'settings', Object.assign({}, S._setx, { budget: M(S.budget), rates: Object.assign({}, S.rates) }));
  return { out, added };
}

/** Puts one shared record (or its deletion) into the website's state. */
function apply(S, cid, k, d, del) {
  const wl = c => c == null ? undefined : (S.wallets.find(w => w.cid === c) || { id: c }).id;
  const cl = c => { if (c == null) return undefined; const x = S.cats.find(y => y.cid === c); if (x) return x.id; const b = c.startsWith('c-') && webIdOfKey(c.slice(2)); return b || c; };
  const nextNum = arr => Math.max(Date.now(), ...arr.map(x => +x.id || 0)) + 1;
  const drop = (arr, x) => { const i = arr.indexOf(x); if (i >= 0) arr.splice(i, 1); };
  switch (k) {
    case 'wallet': {
      let w = S.wallets.find(x => x.cid === cid);
      if (del) { if (w) { if (S.tx.some(x => x.w === w.id || x.to === w.id) || S.subs.some(x => x.w === w.id)) w.hidden = true; else drop(S.wallets, w); } return; } // still used here: hide it instead
      if (!w) { w = { id: S.wallets.some(x => x.id === cid) ? cid + '-' + Date.now() : cid, cid }; S.wallets.push(w); }
      Object.assign(w, { name: d.name || '', kind: d.kind === 'cash' ? 'cash' : 'card', open: A(d.open), hidden: !!d.hidden, _o: +d.order || 0, _x: extra(d, KNOWN.wallet) });
      return;
    }
    case 'category': {
      let c = S.cats.find(x => x.cid === cid) || (d && d.key && S.cats.find(x => BASE_IDS.includes(x.id) && keyOf(x.id) === d.key));
      if (del) { if (c && !BASE_IDS.includes(c.id)) { if (S.tx.some(x => x.cat === c.id)) c.hidden = true; else { drop(S.cats, c); S.limits = S.limits.filter(l => l.cat !== c.id); } } return; }
      if (!c) { c = { id: (d.key && webIdOfKey(d.key)) || cid }; S.cats.push(c); }
      c.cid = cid;
      Object.assign(c, { name: d.name || '', col: '#' + String(d.color || '7A7274').replace('#', ''), ic: phIcon(d.icon), inc: !!d.inc, hidden: !!d.hidden, _o: d.order != null ? +d.order : undefined, _x: extra(d, KNOWN.category) });
      S.limits = S.limits.filter(l => l.cat !== c.id);
      if (d.limit > 0) S.limits.push({ cat: c.id, amt: A(d.limit) });
      return;
    }
    case 'entry': {
      let x = S.tx.find(y => y.cid === cid);
      if (del) { if (x) drop(S.tx, x); return; }
      if (!x) { x = { id: S.nextId++, cid }; S.tx.push(x); }
      const type = TYPE_IN[d.type] || 'exp', fx = d.cur && d.cur !== 'AZN' && d.orig != null;
      Object.assign(x, { d: d.date, t: d.time || '12:00', type, amt: A(d.amount), w: wl(d.wallet), cat: type === 'tr' ? undefined : cl(d.category), cur: fx ? d.cur : 'AZN', orig: fx ? A(d.orig) : undefined,
        note: d.merchant || d.note || '', memo: d.merchant ? (d.note || '') : '', tags: d.tags || '', est: d.check ? true : undefined, settle: !!d.settle, friend: d.friend || '', src: SRC_IN[d.source] || d.source || 'man', _x: extra(d, KNOWN.entry) || {} });
      if (type === 'tr') x.to = wl(d.to); else delete x.to;
      if (d.guessed && type !== 'tr') x.guess = true; else delete x.guess;
      const sp = d.split;
      if (type === 'exp' && sp && Array.isArray(sp.f) && sp.f.length) x.split = { paid: A(sp.paid), f: sp.f.map(f => ({ n: f.n || '', a: A(f.a), s: ['o', 'p', 'f'].includes(f.s) ? f.s : 'o' })) }; else delete x.split;
      return;
    }
    case 'subscription': {
      let s = S.subs.find(y => y.cid === cid);
      if (del) { if (s) drop(S.subs, s); return; }
      if (!s) { s = { id: nextNum(S.subs), cid }; S.subs.push(s); }
      const paid = Object.assign({}, d.paid);
      if (d.next && d.last) { const pm = monthAdd(d.next.slice(0, 7), -1); if (!paid[pm] && d.last.slice(0, 7) >= pm) paid[pm] = d.last; }
      Object.assign(s, { name: d.name || '', price: A(d.amount), cur: d.cur || 'AZN', day: +d.day || 1, w: wl(d.wallet), cat: cl(d.category) || 'subs', paid, _paid0: JSON.stringify(paid), _x: extra(d, KNOWN.subscription) || {} });
      return;
    }
    case 'goal': {
      let g = S.goals.find(y => y.cid === cid);
      if (del) { if (g) drop(S.goals, g); return; }
      if (!g) { g = { id: nextNum(S.goals), cid }; S.goals.push(g); }
      Object.assign(g, { name: d.name || '', target: A(d.target), saved: A(d.saved), archived: !!d.archived, _x: extra(d, KNOWN.goal) });
      return;
    }
    case 'rules': if (!del && d && d.map) {
      S.rules = {}; for (const key in d.map) S.rules[key] = cl(d.map[key]);
      if (Array.isArray(d.ask)) for (const key of d.ask) if (!(key in S.rules)) S.rules[key] = '?';
    } return;
    case 'settings': if (!del && d) {
      S.budget = A(d.budget);
      if (d.rates && typeof d.rates === 'object') { const r = {}; for (const c in d.rates) if (+d.rates[c] > 0) r[c] = +d.rates[c]; S.rates = r; }
      S._setx = extra(d, ['budget', 'rates']);
    } return;
  }
}
function tidy(S) { // after applying: wallets and categories in the shared order
  if (S.wallets.some(w => w._o !== undefined)) { S.wallets.sort((a, b) => (a._o ?? 1e9) - (b._o ?? 1e9)); S.wallets.forEach(w => delete w._o); }
  if (S.cats.some(c => c._o !== undefined)) { S.cats.sort((a, b) => (a._o ?? 1e9) - (b._o ?? 1e9)); S.cats.forEach(c => delete c._o); }
}

/* ---------- Firebase over REST ---------- */
let auth = load(AUTH_KEY);   // { uid, email, name, refresh }
let idTok = null, idExp = 0;
let join = null, joinAnswer = null; // the question shown after signing in to an account that has data
let busy = false, again = false, timer = 0, status = 'idle', errMsg = '', lastJson = null;
const stLoad = () => { const s = load(SYNC_KEY); return s && auth && s.uid === auth.uid ? s : { uid: auth && auth.uid, linked: false, base: {}, rh: {}, cur: null, last: null }; };

class HttpErr extends Error { constructor(m, code) { super(m); this.code = code; } }
async function post(url, body, form) {
  let r;
  try {
    r = await fetch(url, { method: 'POST', headers: Object.assign({ 'Content-Type': form ? 'application/x-www-form-urlencoded' : 'application/json' }, idTok && url.startsWith(FS) ? { Authorization: 'Bearer ' + idTok } : {}), body: form ? body : JSON.stringify(body) });
  } catch (e) { throw new HttpErr('offline', 'offline'); }
  let j = null; try { j = await r.json(); } catch (e) {}
  if (!r.ok) { const m = (j && j.error && (j.error.message || j.error)) || ('HTTP ' + r.status); throw new HttpErr(String(m), r.status); }
  return j;
}
async function token() {
  if (idTok && Date.now() < idExp - 120000) return idTok;
  try {
    const j = await post(STK + '?key=' + encodeURIComponent(CFG.apiKey), 'grant_type=refresh_token&refresh_token=' + encodeURIComponent(auth.refresh), true);
    idTok = j.id_token; idExp = Date.now() + (+j.expires_in || 3600) * 1000;
    if (j.refresh_token && j.refresh_token !== auth.refresh) { auth.refresh = j.refresh_token; save(AUTH_KEY, auth); }
    return idTok;
  } catch (e) {
    if (e.code === 400 || e.code === 401 || e.code === 403) { auth = null; idTok = null; save(AUTH_KEY, null); save(SYNC_KEY, null); status = 'expired'; host.toast(t('signInAgain')); host.refresh(); }
    throw e;
  }
}
const fs = async (path, body) => { await token(); return post(FS + path, body); };

async function pull(cur) {
  const items = []; let after = null;
  const from = cur ? new Date(Date.parse(cur.at) - 120000).toISOString() : null; // re-read two minutes back, in case a write landed late
  for (;;) {
    const q = { from: [{ collectionId: 'items' }], orderBy: [{ field: { fieldPath: 'at' }, direction: 'ASCENDING' }, { field: { fieldPath: '__name__' }, direction: 'ASCENDING' }], limit: 500 };
    if (from) q.where = { fieldFilter: { field: { fieldPath: 'at' }, op: 'GREATER_THAN_OR_EQUAL', value: { timestampValue: from } } };
    if (after) q.startAt = { values: [{ timestampValue: after.at }, { referenceValue: after.name }], before: false };
    const res = await fs(`${DB}/users/${auth.uid}:runQuery`, { structuredQuery: q });
    let n = 0;
    for (const r of res || []) {
      if (!r.document) continue;
      n++;
      const f = r.document.fields || {}, name = r.document.name, at = f.at && f.at.timestampValue;
      items.push({ cid: decodeURIComponent(name.split('/').pop()), k: f.k && f.k.stringValue, d: f.d && f.d.stringValue, x: !!(f.x && f.x.booleanValue), at, name });
      after = { at, name };
    }
    if (n < 500) break;
  }
  return items;
}
async function push(list) {
  for (let i = 0; i < list.length; i += 400) {
    const writes = list.slice(i, i + 400).map(c => ({
      update: { name: `${DB}/users/${auth.uid}/items/${c.cid}`, fields: { k: { stringValue: c.k }, d: { stringValue: c.x ? '' : JSON.stringify(c.d) }, u: { integerValue: String(Date.now()) }, x: { booleanValue: !!c.x } } },
      updateTransforms: [{ fieldPath: 'at', setToServerValue: 'REQUEST_TIME' }],
    }));
    await fs(`${DB}:commit`, { writes });
  }
}
const parsed = it => { if (it.x || !it.d) return null; try { return JSON.parse(it.d); } catch (e) { return null; } };
const byKind = (a, b) => (ORDER[a.k] ?? 9) - (ORDER[b.k] ?? 9);

/* ---------- linking this device to the account ---------- */
const norm = s => String(s || '').trim().toLowerCase();
function matchLocal(S, live) {
  // Same wallet, category, subscription or goal made separately on two devices: use the account's copy.
  const claimed = new Set([...S.wallets, ...S.cats, ...S.subs, ...S.goals, ...S.tx].map(x => x.cid).filter(c => c && live.has(c)));
  const pick = (k, test) => { for (const [cid, r] of live) if (r.k === k && !claimed.has(cid) && test(r.d)) { claimed.add(cid); return cid; } return null; };
  for (const w of S.wallets) if (!w.cid || !live.has(w.cid)) { const c = pick('wallet', d => d.kind === w.kind && (w.kind === 'cash' || norm(d.name) === norm(w.name))); if (c) w.cid = c; }
  for (const c of S.cats) if (!BASE_IDS.includes(c.id) && (!c.cid || !live.has(c.cid))) { const m = pick('category', d => !d.key && !!d.inc === !!c.inc && norm(d.name) === norm(c.name)); if (m) c.cid = m; }
  for (const s of S.subs) if (!s.cid || !live.has(s.cid)) { const m = pick('subscription', d => norm(d.name) === norm(s.name)); if (m) s.cid = m; }
  for (const g of S.goals) if (!g.cid || !live.has(g.cid)) { const m = pick('goal', d => norm(d.name) === norm(g.name)); if (m) g.cid = m; }
  // The same payment on both devices (same day, minute, amount, type and wallet) is kept once.
  const sig = d => [d.date, d.time, d.type, d.amount, d.wallet].join('|');
  const pool = new Map();
  for (const [cid, r] of live) if (r.k === 'entry' && !claimed.has(cid)) { const s = sig(r.d); if (!pool.has(s)) pool.set(s, []); pool.get(s).push(cid); }
  const { out } = records(S);
  for (const x of S.tx) {
    if (live.has(x.cid)) continue;
    const r = out.get(x.cid), l = r && pool.get(sig(r.d));
    if (l && l.length) x.cid = l.shift();
  }
}

async function link(S) {
  const remote = await pull(null), live = new Map();
  for (const it of remote) { const d = parsed(it); if (d) live.set(it.cid, { k: it.k, d }); }
  const st = stLoad();
  st.cur = remote.length ? { at: remote[remote.length - 1].at, name: remote[remote.length - 1].name } : null;
  const accountHas = [...live.values()].some(r => ['entry', 'subscription', 'goal'].includes(r.k) || (r.k === 'wallet' && !r.d.hidden));
  const localHas = !S.sample && ((S.tx || []).length || (S.subs || []).length || (S.goals || []).length);
  const owner = load(OWNER_KEY), answer = joinAnswer; joinAnswer = null;
  if (answer === 'account') {
    // "Use my account's data": this device starts over with exactly what the account has.
    const keep = { lang: S.lang, theme: S.theme, large: S.large };
    S = host.blank(S.lang); Object.assign(S, keep, { onboarded: true });
  } else if (S.onboarded && accountHas && localHas && owner !== auth.uid) {
    // Never join two sets of data without asking, and never join two different accounts.
    join = { other: !!owner };
    return { st, msg: null, ask: true };
  }
  const fresh = !S.onboarded || S.sample;
  if (fresh) {
    // A new or sample device: take what the account has, if anything.
    if (![...live.values()].some(r => r.k === 'wallet' && !r.d.hidden)) return { st, msg: null, empty: true };
    const keep = { lang: S.lang, theme: S.theme, large: S.large };
    S = host.blank(S.lang); Object.assign(S, keep);
  } else matchLocal(S, live);
  const sorted = remote.filter(it => it.k).sort(byKind);
  for (const it of sorted) { const d = parsed(it); if (d) apply(S, it.cid, it.k, d, false); else if (it.x && !fresh) apply(S, it.cid, it.k, null, true); }
  tidy(S);
  if (fresh) { S.onboarded = true; S.sample = false; }
  const { out } = records(S);
  const up = [];
  for (const [cid, r] of out) if (!live.has(cid)) up.push({ cid, k: r.k, d: r.d });
  // Built-in rows (settings, rules) only count as news when this device actually has something there.
  await push(up);
  st.base = {}; st.rh = {};
  for (const [cid, r] of out) st.base[cid] = recHash(r);
  for (const it of remote) { const d = parsed(it); if (d) st.rh[it.cid] = recHash({ k: it.k, d }); }
  st.linked = true;
  save(OWNER_KEY, auth.uid);
  host.set(S);
  const n = up.filter(c => !(c.k === 'category' && c.d.key) && c.k !== 'settings' && c.k !== 'rules').length;
  return { st, msg: fresh || answer === 'account' ? t('restoredCloud') : n ? t('mergedT', { n }) : t('signedInT') };
}

/* ---------- one round: send what changed here, then fetch what changed elsewhere ---------- */
async function round(manual) {
  let S = host.get();
  let st = stLoad();
  if (!S.onboarded || S.sample) { if (st.linked) { st = { uid: auth.uid, linked: false, base: {}, rh: {}, cur: null }; save(SYNC_KEY, st); } }
  if (!st.linked) {
    const r = await link(S);
    if (r.ask) return null;
    st = r.st; st.last = Date.now(); save(SYNC_KEY, st);
    if (r.empty) return manual && !S.sample ? t('cloudEmpty') : null;
    host.save(); host.refresh();
    return r.msg;
  }
  if (load(OWNER_KEY) !== auth.uid) save(OWNER_KEY, auth.uid);
  // 1. send
  let { out, added } = records(S);
  const ch = [];
  for (const [cid, r] of out) { const h = recHash(r); if (st.base[cid] !== h) ch.push({ cid, k: r.k, d: r.d, h }); }
  const gone = Object.keys(st.base).filter(cid => !out.has(cid));
  if (gone.length > 20 && gone.length > Object.keys(st.base).length / 2) {
    // Most things vanished at once (a restored backup, say). Don't delete them from the account and don't join the two: link again and ask.
    save(OWNER_KEY, null); st.linked = false; save(SYNC_KEY, st); return round(manual);
  }
  for (const cid of gone) ch.push({ cid, k: st.base[cid].split(':')[0], x: true });
  if (added) host.save();
  if (ch.length) {
    await push(ch);
    for (const c of ch) { if (c.x) { delete st.base[c.cid]; delete st.rh[c.cid]; } else { st.base[c.cid] = c.h; st.rh[c.cid] = c.h; } }
    save(SYNC_KEY, st);
  }
  // 2. fetch
  const items = await pull(st.cur);
  if (items.length) st.cur = { at: items[items.length - 1].at, name: items[items.length - 1].name };
  S = host.get();
  const touched = [];
  for (const it of items.filter(i => i.k).sort(byKind)) {
    if (it.x) {
      if (st.base[it.cid] === undefined && st.rh[it.cid] === undefined) continue;
      apply(S, it.cid, it.k, null, true); delete st.base[it.cid]; delete st.rh[it.cid]; touched.push(null); continue;
    }
    const d = parsed(it); if (!d) continue;
    const h = recHash({ k: it.k, d });
    if (st.rh[it.cid] === h) continue;
    apply(S, it.cid, it.k, d, false); st.rh[it.cid] = h; touched.push(it.cid);
  }
  if (touched.length) {
    tidy(S);
    const now = records(S).out;
    for (const cid of touched) if (cid && now.has(cid)) st.base[cid] = recHash(now.get(cid));
    host.save(); host.refresh();
  }
  st.last = Date.now(); save(SYNC_KEY, st);
  return null;
}

async function sync(manual) {
  if (!ON || !auth || join) return;
  if (busy) { again = true; return; }
  busy = true; status = 'busy'; if (manual) host.refresh();
  try {
    const msg = await round(manual);
    status = host.get().sample ? 'sample' : 'ok'; errMsg = '';
    if (msg) host.toast(msg);
  } catch (e) {
    if (!auth) status = 'expired';
    else { status = e.code === 'offline' ? 'offline' : 'error'; errMsg = e.message || String(e); }
    if (window.console) console.warn('sync', e);
  } finally {
    busy = false;
    host.refresh(true);
    if (again) { again = false; schedule(1500); }
  }
}
function schedule(ms) { clearTimeout(timer); timer = setTimeout(() => sync(false), ms); }

/* ---------- sign in with Google ---------- */
function signIn() {
  const state = rnd(), nonce = rnd();
  save(PEND_KEY, { state, nonce, t: Date.now() });
  const p = new URLSearchParams({ client_id: CFG.webClientId, redirect_uri: new URL('auth.html', location.href).href, response_type: 'id_token', scope: 'openid email profile', nonce, state: state + '.web', prompt: 'select_account' });
  location.href = 'https://accounts.google.com/o/oauth2/v2/auth?' + p;
}
function jwt(tok) { try { const b = tok.split('.')[1].replace(/-/g, '+').replace(/_/g, '/'); return JSON.parse(decodeURIComponent(escape(atob(b + '==='.slice((b.length + 3) % 4))))); } catch (e) { return {}; } }
async function finishSignIn(idToken) {
  const j = await post(IDT + 'accounts:signInWithIdp?key=' + encodeURIComponent(CFG.apiKey), { postBody: 'id_token=' + encodeURIComponent(idToken) + '&providerId=google.com', requestUri: location.origin + location.pathname, returnSecureToken: true, returnIdpCredential: true });
  auth = { uid: j.localId, email: j.email || '', name: j.displayName || '', refresh: j.refreshToken };
  idTok = j.idToken; idExp = Date.now() + (+j.expiresIn || 3600) * 1000;
  save(AUTH_KEY, auth);
  const st = load(SYNC_KEY); if (!st || st.uid !== auth.uid) save(SYNC_KEY, null);
  await sync(true);
}
async function checkReturn() {
  const ret = load(RET_KEY), pend = load(PEND_KEY);
  if (!ret) return;
  save(RET_KEY, null); save(PEND_KEY, null);
  const p = new URLSearchParams(ret), st = (p.get('state') || '').replace(/\.web$/, ''), tok = p.get('id_token');
  if (p.get('error') === 'access_denied') return; // the person closed the Google page
  if (!pend || pend.state !== st || !tok || jwt(tok).nonce !== pend.nonce || Date.now() - pend.t > 30 * 60000) { host.toast(t('signInErr')); return; }
  try { await finishSignIn(tok); } catch (e) { host.toast(t('signInErr')); if (window.console) console.warn('sign-in', e); host.refresh(); }
}
function signOut(ask) {
  if (ask && !confirm(t('signOutAsk'))) return;
  join = null; joinAnswer = null;
  auth = null; idTok = null; status = 'idle';
  save(AUTH_KEY, null); save(SYNC_KEY, null);
  host.refresh();
}

/* ---------- what the app calls ---------- */
const timeStr = ms => { try { return new Intl.DateTimeFormat(host.loc(), { hour: '2-digit', minute: '2-digit' }).format(new Date(ms)); } catch (e) { return ''; } };
function section() {
  if (!ON) return '';
  if (!auth) return `<section class="card pad"><h2 class="h" style="margin-top:0">${t('syncTitle')}</h2><p class="t2 para" style="margin:0 0 10px">${t('syncHint')}</p><button class="btn" data-act="signin">${G} ${t('signIn')}</button></section>`;
  if (join) return `<section class="card pad"><h2 class="h" style="margin-top:0">${t('syncTitle')}</h2><p class="t1 para" style="margin:0 0 2px">${t('signedAs', { e: host.esc(auth.email || auth.name) })}</p><p class="t2 para" style="margin:0 0 10px" role="status">${t('syncWaiting')}</p>
  <h3 class="h" style="margin:8px 0 4px">${t('joinTitle')}</h3><p class="t2 para" style="margin:0 0 10px">${t(join.other ? 'joinOther' : 'joinText')}</p>
  <button class="btn" data-act="join-account">${t('useAccount')}</button><p class="t2 para" style="margin:4px 0 10px">${t('useAccountHint')}</p>
  <button class="link" data-act="join-cancel">${t('joinCancel')}</button></section>`;
  const st = load(SYNC_KEY) || {};
  const line = status === 'busy' ? t('syncing') : status === 'offline' ? t('syncOffline') : status === 'error' ? t('syncErr', { e: host.esc(errMsg) }) : status === 'sample' ? t('sampleNoSync') : st.last ? t('syncedAt', { d: timeStr(st.last) }) : '';
  return `<section class="card pad"><h2 class="h" style="margin-top:0">${t('syncTitle')}</h2><p class="t1 para" style="margin:0 0 2px">${t('signedAs', { e: host.esc(auth.email || auth.name) })}</p><p class="t2 para" style="margin:0 0 10px" id="syncline" role="status">${line}</p>
  <div class="btns"><button class="btn sec" data-act="syncnow"${status === 'busy' ? ' disabled' : ''}>${t('syncNow')}</button><button class="link" data-act="signout">${t('signOut')}</button></div></section>`;
}
const G = '<svg viewBox="0 0 24 24" aria-hidden="true" class="ico" style="fill:currentColor;stroke:none"><path d="M21.6 12.2c0-.7-.1-1.4-.2-2H12v3.8h5.4a4.6 4.6 0 01-2 3v2.5h3.2c1.9-1.7 3-4.3 3-7.3z"/><path d="M12 22c2.7 0 5-.9 6.6-2.5l-3.2-2.5c-.9.6-2 1-3.4 1-2.6 0-4.8-1.8-5.6-4.1H3.1v2.6A10 10 0 0012 22z"/><path d="M6.4 13.9a6 6 0 010-3.8V7.5H3.1a10 10 0 000 9z"/><path d="M12 6c1.5 0 2.8.5 3.8 1.5l2.9-2.9A10 10 0 003.1 7.5l3.3 2.6C7.2 7.8 9.4 6 12 6z"/></svg>';
function act(a) {
  switch (a) {
    case 'signin': signIn(); return true;
    case 'signout': signOut(true); return true;
    case 'syncnow': sync(true); return true;
    case 'join-account': if (join) { join = null; joinAnswer = 'account'; sync(true); } return true;
    case 'join-cancel': signOut(false); return true;
  }
  return false;
}

if (ON) {
  window.addEventListener('online', () => schedule(500));
  document.addEventListener('visibilitychange', () => { if (!document.hidden) schedule(800); });
  setInterval(() => { if (!document.hidden && auth) sync(false); }, 90000);
  setTimeout(() => { checkReturn().then(() => { if (auth) sync(false); }); }, 0);
}

const api = {
  on: ON,
  signedIn: () => !!auth,
  section,
  onboardingButton: () => ON && !auth ? `<button class="link" data-act="signin">${t('signIn')}</button>` : '',
  act,
  /** Called after every save of the app's data. */
  changed(json) { if (json === lastJson) return; lastJson = json; if (!ON || !auth) return; if (busy) again = true; else schedule(2500); },
  /** Erasing this device: stop syncing first so the account keeps its copy. */
  beforeErase() { if (auth) signOut(false); },
  /** A restored backup is new data on this device, signed in or not: the next link asks before touching it, never joins it with the account. */
  relink() { save(OWNER_KEY, null); const st = load(SYNC_KEY); if (st) { st.linked = false; save(SYNC_KEY, st); } },
  // for tests
  _finishSignIn: finishSignIn, _sync: sync, _records: S => records(S).out, _host: host,
};
if (EMU) window.QQSyncTest = api;
return api;
};
