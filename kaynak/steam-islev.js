// Gamerack: Steam kütüphanesini aktarma (Supabase Edge Function, adı: steam)
// Üye Steam'in kendi sayfasında giriş yapar. Bu işlev o girişin gerçek olduğunu Steam'e sorar,
// yalnız o kişinin oyun listesini alır ve üyenin tarayıcısına verir. Hiçbir şey saklamaz, kayda yazmaz.
// Anahtar yalnız Supabase'deki STEAM_ANAHTARI gizli değerinde durur.
const SITE = 'https://gamerack.org'
const BASLIK = {
  'access-control-allow-origin': SITE,
  'access-control-allow-headers': 'authorization, apikey, content-type, x-client-info',
  'access-control-allow-methods': 'GET, POST, OPTIONS',
  'content-type': 'application/json',
  'cache-control': 'no-store',
  'x-content-type-options': 'nosniff',
  vary: 'origin',
}
const yanit = (kod, veri) => new Response(JSON.stringify(veri), { status: kod, headers: BASLIK })
const sor = (adres, ayar = {}) => fetch(adres, { redirect: 'error', signal: AbortSignal.timeout(12000), ...ayar })
const anahtar = () => (Deno.env.get('STEAM_ANAHTARI') || '').trim()

// Anahtar çalışıyor mu? Kimsenin bilgisi sorulmaz; sonuç bir süre bellekte tutulur
let durum = { son: 0, sonuc: 'yok' }
const anahtarBak = async () => {
  if (Date.now() < durum.son) return durum.sonuc
  let sonuc = 'yok'
  if (anahtar()) {
    try {
      const r = await sor('https://api.steampowered.com/ISteamWebAPIUtil/GetSupportedAPIList/v1/?key=' + encodeURIComponent(anahtar()))
      await r.body?.cancel()
      sonuc = r.ok ? 'tamam' : r.status === 401 || r.status === 403 ? 'gecersiz' : 'steam_hata'
    } catch { sonuc = 'steam_hata' }
  }
  durum = { son: Date.now() + (sonuc === 'tamam' ? 600000 : 30000), sonuc }
  return sonuc
}

// Gamerack üyesi mi?
const uyeMi = async (istek) => {
  const izin = istek.headers.get('authorization') || '', apikey = istek.headers.get('apikey') || ''
  if (!/^Bearer [\w-]+\.[\w-]+\.[\w-]+$/.test(izin) || !apikey) return false
  const r = await sor(Deno.env.get('SUPABASE_URL') + '/auth/v1/user', { headers: { authorization: izin, apikey } })
  const u = r.ok ? await r.json() : null
  return !!u?.id && u.role === 'authenticated'
}

// Steam girişini doğrular ve Steam numarasını verir; geçerli değilse null
const GEREK = ['op_endpoint', 'claimed_id', 'identity', 'return_to', 'response_nonce']
const kimlik = async (p) => {
  const g = (k) => typeof p['openid.' + k] === 'string' ? p['openid.' + k] : ''
  if (g('ns') !== 'http://specs.openid.net/auth/2.0' || g('mode') !== 'id_res' || g('op_endpoint') !== 'https://steamcommunity.com/openid/login') return null
  const no = /^https:\/\/steamcommunity\.com\/openid\/id\/(7656\d{13})$/.exec(g('claimed_id'))?.[1]
  if (!no || g('identity') !== g('claimed_id')) return null
  const imzali = g('signed').split(',')
  if (!GEREK.every((k) => imzali.includes(k))) return null
  let donus
  try { donus = new URL(g('return_to')) } catch { return null }
  if (donus.origin !== SITE || !['/', '/en.html', '/index.html'].includes(donus.pathname)) return null
  const an = Date.parse(g('response_nonce').slice(0, 20))
  if (!(Math.abs(Date.now() - an) < 600000)) return null
  const b = new URLSearchParams()
  for (const k of ['ns', 'assoc_handle', 'signed', 'sig']) b.set('openid.' + k, g(k))
  for (const k of imzali) if (/^[a-z_]{1,30}$/.test(k)) b.set('openid.' + k, g(k))
  b.set('openid.mode', 'check_authentication')
  const r = await sor('https://steamcommunity.com/openid/login', { method: 'POST', body: b })
  return r.ok && /^is_valid:true$/m.test(await r.text()) ? no : null
}

Deno.serve(async (istek) => {
  try {
    if (istek.method === 'OPTIONS') return new Response(null, { status: 204, headers: BASLIK })
    if (istek.method === 'GET') return yanit(200, { durum: await anahtarBak() })
    if (istek.method !== 'POST') return yanit(405, { hata: 'gecersiz' })
    if (!await uyeMi(istek)) return yanit(401, { hata: 'giris_yok' })
    const metin = await istek.text()
    if (metin.length > 6000) return yanit(413, { hata: 'gecersiz' })
    let p
    try { p = JSON.parse(metin) } catch { return yanit(400, { hata: 'gecersiz' }) }
    if (!p || typeof p !== 'object') return yanit(400, { hata: 'gecersiz' })
    if (!anahtar()) return yanit(503, { hata: 'anahtar' })
    const no = await kimlik(p)
    if (!no) return yanit(403, { hata: 'steam_dogrulanamadi' })
    const q = new URLSearchParams({ key: anahtar(), steamid: no, include_appinfo: 'false', include_played_free_games: 'true', format: 'json' })
    const r = await sor('https://api.steampowered.com/IPlayerService/GetOwnedGames/v1/?' + q)
    if (!r.ok) { await r.body?.cancel(); return yanit(502, { hata: r.status === 401 || r.status === 403 ? 'anahtar' : r.status === 429 ? 'steam_yogun' : 'steam_hata' }) }
    const c = (await r.json())?.response
    // Oyun listesi gizliyse Steam boş yanıt verir
    if (!c || c.game_count === undefined) return yanit(200, { gizli: true })
    return yanit(200, { oyun: (c.games || []).map((o) => [o.appid, o.playtime_forever || 0, o.playtime_2weeks || 0]) })
  } catch {
    // Ayrıntı yazılmaz: hata metninde anahtarlı adres olabilir
    return yanit(502, { hata: 'steam_hata' })
  }
})
