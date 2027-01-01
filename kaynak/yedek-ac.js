// Gamerack yedeğini açar ve yeni bir veritabanına yüklenecek SQL dosyasına çevirir.
// Kullanım: node yedek-ac.js yedek.gamerack geri.sql   (parola sorulur; YEDEK_PAROLA ile de verilebilir)
// Yeni projede önce kurulum SQL dosyaları çalıştırılır, sonra geri.sql. Üyeler "Şifremi unuttum" ile yeni şifre alır.
const fs = require('fs'), cr = require('crypto'), zlib = require('zlib'), rl = require('readline');
const ac = (b, parola) => { if (b.subarray(0, 8).toString() !== 'GRYEDEK1') throw Error('Bu bir Gamerack yedeği değil.');
  const a = cr.pbkdf2Sync(parola.normalize('NFC'), b.subarray(8, 24), 600000, 32, 'sha256'), d = cr.createDecipheriv('aes-256-gcm', a, b.subarray(24, 36)); d.setAuthTag(b.subarray(-16));
  try { return JSON.parse(zlib.gunzipSync(Buffer.concat([d.update(b.subarray(36, -16)), d.final()]))); } catch { throw Error('Parola yanlış ya da dosya bozuk.'); } };
const q = s => "'" + String(s).replace(/'/g, "''") + "'", ad = s => '"' + s.replace(/"/g, '""') + '"';
const sql = y => { const p = ["set standard_conforming_strings = on;\nbegin;\nset local session_replication_role = replica;\nset local statement_timeout = 0;"], par = (l, n = 300) => Array.from({ length: Math.ceil(l.length / n) }, (_, i) => q(JSON.stringify(l.slice(i * n, i * n + n))) + '::jsonb');
  for (const l of par(y.tablolar['auth.users'] || [])) p.push(`insert into auth.users(instance_id, id, aud, role, email, encrypted_password, email_confirmed_at, raw_app_meta_data, raw_user_meta_data, created_at, updated_at, confirmation_token, recovery_token, email_change, email_change_token_new)
select '00000000-0000-0000-0000-000000000000', (x->>'id')::uuid, 'authenticated', 'authenticated', x->>'email', '', (x->>'email_confirmed_at')::timestamptz, '{"provider":"email","providers":["email"]}', coalesce(x->'raw_user_meta_data', '{}'), coalesce((x->>'created_at')::timestamptz, now()), now(), '', '', '', '' from jsonb_array_elements(${l}) x on conflict do nothing;`);
  p.push(`insert into auth.identities(provider_id, user_id, identity_data, provider, created_at, updated_at) select u.id::text, u.id, jsonb_build_object('sub', u.id::text, 'email', u.email, 'email_verified', u.email_confirmed_at is not null), 'email', now(), now() from auth.users u where not exists (select 1 from auth.identities i where i.user_id = u.id);`);
  for (const [t, l] of Object.entries(y.tablolar)) if (t !== 'auth.users' && l.length) { const k = Object.keys(l[0]).map(ad).join(', '); for (const b of par(l)) p.push(`insert into public.${ad(t)}(${k}) overriding system value select ${k} from jsonb_populate_recordset(null::public.${ad(t)}, ${b}) on conflict do nothing;`); }
  // Yedek alınırken silinmiş bir şeye bağlı kalan satırlar temizlenir, numaralar kaldığı yerden sürer
  p.push(`do $t$ declare f record; s record; n bigint; d bigint; begin
  loop d := 0;
    for f in select c.conrelid::regclass as t, c.confrelid::regclass as u, (select string_agg(format('t.%I is not null', a.attname), ' and ') from unnest(c.conkey) k join pg_attribute a on a.attrelid = c.conrelid and a.attnum = k) as dolu,
        (select string_agg(format('u.%I = t.%I', b.attname, a.attname), ' and ') from unnest(c.conkey, c.confkey) k(x, y) join pg_attribute a on a.attrelid = c.conrelid and a.attnum = k.x join pg_attribute b on b.attrelid = c.confrelid and b.attnum = k.y) as es
      from pg_constraint c where c.contype = 'f' and c.connamespace = 'public'::regnamespace loop
      execute format('delete from %s t where %s and not exists (select 1 from %s u where %s)', f.t, f.dolu, f.u, f.es); get diagnostics n = row_count; d := d + n;
    end loop; exit when d = 0; end loop;
  for s in select c.oid::regclass as t, a.attname as k from pg_class c join pg_attribute a on a.attrelid = c.oid where c.relnamespace = 'public'::regnamespace and c.relkind = 'r' and a.attidentity <> '' and not a.attisdropped loop
    execute format('select setval(pg_get_serial_sequence(%L, %L), coalesce(max(%I), 0) + 1, false) from %s', s.t, s.k, s.k, s.t); end loop; end $t$;\ncommit;`);
  return p.join('\n') + '\n'; };
module.exports = { ac, sql };
if (require.main === module) { const [, , g, c] = process.argv; if (!g || !c) { console.error('Kullanım: node yedek-ac.js yedek.gamerack geri.sql'); process.exit(1); }
  const is = p => { try { const y = ac(fs.readFileSync(g), p); fs.writeFileSync(c, sql(y), { mode: 0o600 }); console.log(`${y.t} tarihli yedek açıldı.`); for (const [t, l] of Object.entries(y.tablolar)) console.log(`  ${t}: ${l.length}`); } catch (e) { console.error(e.message); process.exit(1); } };
  if (process.env.YEDEK_PAROLA) is(process.env.YEDEK_PAROLA); else { const r = rl.createInterface({ input: process.stdin, output: process.stdout }); r.question('Yedek parolası: ', p => { r.close(); is(p); }); } }
