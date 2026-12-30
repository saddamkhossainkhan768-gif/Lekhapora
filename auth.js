// LekhaPora accounts — Supabase Auth (same project as SBD).
// Publishable key is a public client key; data is protected by RLS.
const SUPABASE_URL = 'https://boqtdvxjuxpwyrdajvvo.supabase.co';
const SUPABASE_PUBLISHABLE_KEY = 'sb_publishable_aamsJtcYE2G0X5HFnYKSIA_Tz0EAeL4';
const sb = window.supabase.createClient(SUPABASE_URL, SUPABASE_PUBLISHABLE_KEY);
const ROLE_BN = { reader: 'পাঠক', author: 'লেখক', both: 'লেখক ও পাঠক' };

function bnError(e) {
  const m = (e && e.message) || '';
  if (/already registered|already exists/i.test(m)) return 'এই ইমেইলে আগে থেকে অ্যাকাউন্ট আছে। লগইন করুন।';
  if (/invalid login credentials/i.test(m)) return 'ইমেইল বা পাসওয়ার্ড ভুল। আবার চেষ্টা করুন।';
  if (/email not confirmed/i.test(m)) return 'ইমেইল নিশ্চিত করা হয়নি। ইনবক্সে পাঠানো লিংকে চাপ দিন (স্প্যাম ফোল্ডারও দেখুন)।';
  if (/password.*(least|short|6)/i.test(m)) return 'পাসওয়ার্ড কমপক্ষে ৬ অক্ষরের হতে হবে।';
  if (/valid email|invalid.*email/i.test(m)) return 'সঠিক ইমেইল ঠিকানা লিখুন।';
  if (/rate limit|too many/i.test(m)) return 'অনেকবার চেষ্টা হয়েছে। কিছুক্ষণ পরে আবার চেষ্টা করুন।';
  return 'সমস্যা হয়েছে: ' + m;
}
function setMsg(id, text, ok) {
  const el = document.getElementById(id);
  if (el) { el.textContent = text; el.style.background = ok ? '#e7f2ec' : '#fff8e1'; }
}
async function getProfile(userId) {
  const { data } = await sb.from('lekhapora_profiles').select('*').eq('id', userId).maybeSingle();
  return data;
}
// Update nav on every page that loads this script.
document.addEventListener('DOMContentLoaded', async () => {
  const { data: { session } } = await sb.auth.getSession();
  if (!session) return;
  document.querySelectorAll('nav a').forEach(a => {
    const h = a.getAttribute('href');
    if (h === 'login.html') { a.textContent = 'আমার অ্যাকাউন্ট'; a.href = 'dashboard.html'; }
    if (h === 'signup.html') { a.textContent = 'লগআউট'; a.href = '#'; a.classList.remove('btn');
      a.addEventListener('click', async e => { e.preventDefault(); await sb.auth.signOut(); location.href = 'index.html'; }); }
  });
});
const ADMIN_EMAIL = 'saddamkhossainkhan768@gmail.com';
const STATUS_BN = { pending: 'যাচাই চলছে', approved: 'প্রকাশিত', rejected: 'গ্রহণ করা হয়নি' };
function esc(s){return String(s||'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]))}
function coverUrl(path){return path?sb.storage.from('lekhapora-covers').getPublicUrl(path).data.publicUrl:''}

const ORDER_STATUS_BN={pending:'যাচাই চলছে',paid:'পরিশোধিত — বই পাবেন',rejected:'গ্রহণ করা হয়নি'};
