-- Gamerack: forumun dördüncü bölümü. Oyunların forum sayfası, kendiliğinden açılan konular, neler yeni, canlı konu, yanıt sıralama, gelişmiş anket, kupalar ve aylık sıralama, konu önizlemesi.
-- forum3.sql ve magaza.sql'den sonra, Supabase SQL Editor'e bütünüyle yapıştırılıp çalıştırılır. Yeniden çalıştırmak zarar vermez.

-- ---- Site hesabı: kendiliğinden açılan konular bu adla yazılır. Şifresi ve e-postası yoktur, kimse bu hesapla giriş yapamaz
create or replace function public.site_uye() returns uuid language sql immutable set search_path = '' as $$ select '00000000-0000-4000-8000-000000000001'::uuid $$;
-- "Gamerack" adı üyelere yasaktır; yalnız site hesabı alabilir
create or replace function public.ad_denet() returns trigger language plpgsql set search_path = '' as $$
begin if new.id <> public.site_uye() and public.ad_yasak(new.ad) then raise exception 'ad_yasak' using errcode = '23514'; end if; return new; end $$;
do $$ declare v jsonb := jsonb_build_object('instance_id', '00000000-0000-0000-0000-000000000000', 'id', public.site_uye(), 'aud', 'authenticated', 'role', 'authenticated', 'encrypted_password', '',
    'raw_app_meta_data', '{}'::jsonb, 'raw_user_meta_data', jsonb_build_object('ad', 'Gamerack', 'acik', false), 'created_at', now(), 'updated_at', now(), 'banned_until', '2999-01-01T00:00:00Z',
    'confirmation_token', '', 'recovery_token', '', 'email_change_token_new', '', 'email_change', '', 'email_change_token_current', '', 'phone_change', '', 'phone_change_token', '', 'reauthentication_token', ''); s text; begin
  if not exists (select 1 from auth.users where id = public.site_uye()) then
    select string_agg(format('%I', a.attname), ', ') into s from pg_attribute a where a.attrelid = 'auth.users'::regclass and a.attnum > 0 and not a.attisdropped and a.attgenerated = '' and v ? a.attname::text;
    execute format('insert into auth.users (%1$s) select %1$s from jsonb_populate_record(null::auth.users, $1)', s) using v;
  end if;
  insert into public.uyeler (id, ad, acik) values (public.site_uye(), 'Gamerack', false) on conflict (id) do nothing;
  update public.uyeler set mesaj = false, duvar = false, acik = false where id = public.site_uye(); end $$;

-- ---- Tablolar
-- Kendiliğinden açılan konular: her hafta ve her oyun için en çok bir kez
create table if not exists public.site_konu (anahtar text primary key check (length(anahtar) <= 90), konu bigint references public.gonderi on delete set null, t timestamptz not null default now());
create index if not exists site_konu_konu on public.site_konu (konu);
-- Çıkan oyunlara en son ne zaman bakıldığı
create table if not exists public.site_is (ad text primary key, t timestamptz not null default now());
-- Şu an yazanlar: üye başına tek satır, on saniye sonra geçersizdir. Yazılan metin tutulmaz
create table if not exists public.yaziyor (uye uuid primary key references public.uyeler on delete cascade, konu bigint not null references public.gonderi on delete cascade, t timestamptz not null default now());
create index if not exists yaziyor_konu on public.yaziyor (konu, t desc);
do $$ declare x text; begin
  foreach x in array array['site_konu','site_is','yaziyor'] loop
    execute format('alter table public.%I enable row level security', x);
    execute format('revoke all on public.%I from anon, authenticated', x);
  end loop; end $$;

-- ---- Anket: 10 seçeneğe kadar, birden çok seçim, bitiş zamanı, oyun değiştirilip değiştirilemeyeceği
alter table public.gonderi add column if not exists anket_cok smallint not null default 1 check (anket_cok between 1 and 10);
alter table public.gonderi add column if not exists anket_bit timestamptz;
alter table public.gonderi add column if not exists anket_deg boolean not null default true;
alter table public.gonderi drop constraint if exists gonderi_secenek_check;
alter table public.gonderi add constraint gonderi_secenek_check check (cardinality(secenek) between 2 and 10);
-- no ilk seçimdir; birden çok seçimde hepsi nolar'dadır
alter table public.gonderi_oy add column if not exists nolar smallint[] check (cardinality(nolar) between 1 and 10);
alter table public.gonderi_oy drop constraint if exists gonderi_oy_no_check;
alter table public.gonderi_oy add constraint gonderi_oy_no_check check (no between 0 and 9);

-- Konu açma: anketin ayarları da birlikte gelir. cok: kaç seçenek işaretlenebilir, gun: kaç gün sonra biter (boşsa bitmez)
drop function if exists public.konu_ac(text, text, text, text, text, text[]);
create or replace function public.konu_ac(bas text, yazi text, bol text, hangi text default null, hangi_ad text default null, sec text[] default null, cok int default 1, gun int default null, degisir boolean default true)
returns bigint language plpgsql security definer set search_path = '' as $$
declare b uuid := public.uye_sart(); n bigint; s text[]; begin
  bas := public.baslik_sart(bas); yazi := public.yazi_sart(yazi);
  if bol is null or bol not in ('genel','oyun','oneri','haber','yardim','site') then raise exception 'gecersiz'; end if;
  perform public.yazi_hizi(b, yazi, null);
  if sec is not null then
    s := array(select btrim(x) from unnest(sec) with ordinality q(x, i) where btrim(coalesce(x, '')) <> '' order by i);
    if cardinality(s) not between 2 and 10 or exists (select 1 from unnest(s) x where length(x) > 60)
      or (select count(distinct lower(x)) from unnest(s) x) <> cardinality(s) or coalesce(cok, 1) not between 1 and cardinality(s) or gun not between 1 and 90 then raise exception 'gecersiz'; end if;
  end if;
  insert into public.gonderi (uye, baslik, metin, bolum, oyun, oyun_ad, secenek, anket_cok, anket_bit, anket_deg)
    values (b, bas, yazi, bol, hangi, case when hangi is not null then left(btrim(hangi_ad), 160) end, s, case when s is null then 1 else coalesce(cok, 1) end, case when s is not null then now() + make_interval(days => gun) end, s is null or coalesce(degisir, true)) returning id into n;
  return n; end $$;
-- Oy verme: boş liste oyu geri çeker
create or replace function public.anket_ver(hangi bigint, siralar int[]) returns void language plpgsql security definer set search_path = '' as $$
declare b uuid := public.uye_sart(); g public.gonderi; s smallint[]; begin
  select * into g from public.gonderi x where x.id = hangi and x.secenek is not null for share;
  if g.id is null or not public.gonderi_gorunur(hangi) then raise exception 'gonderi_yok'; end if;
  if g.anket_bit <= now() then raise exception 'anket_kapali'; end if;
  if not g.anket_deg and exists (select 1 from public.gonderi_oy o where o.gonderi = hangi and o.uye = b) then raise exception 'oy_kesin'; end if;
  s := array(select distinct x::smallint from unnest(siralar) x where x is not null order by 1);
  if cardinality(s) = 0 then delete from public.gonderi_oy o where o.gonderi = hangi and o.uye = b; return; end if;
  if cardinality(s) > g.anket_cok or s[1] < 0 or s[cardinality(s)] >= cardinality(g.secenek) then raise exception 'gecersiz'; end if;
  insert into public.gonderi_oy (gonderi, uye, no, nolar) values (hangi, b, s[1], s) on conflict (gonderi, uye) do update set no = excluded.no, nolar = excluded.nolar; end $$;
create or replace function public.gonderi_oyla(hangi bigint, sira int) returns void language sql security definer set search_path = '' as $$ select public.anket_ver(hangi, array[sira]) $$;
create or replace function public.anket_bitir(hangi bigint) returns void language plpgsql security definer set search_path = '' as $$
declare b uuid := public.uye_sart(); begin
  update public.gonderi g set anket_bit = now() where g.id = hangi and g.secenek is not null and (g.uye = b or public.mod_mi()) and (g.anket_bit is null or g.anket_bit > now());
  if not found then raise exception 'yetki_yok' using errcode = '42501'; end if; end $$;

-- ---- Konu: yanıtlar en eski, en yeni ya da en beğenilen sırasıyla (dizi: eski, yeni, begeni). no, yanıtın zaman sırasındaki yeridir
drop function if exists public.konu_oku(bigint, int);
drop function if exists public.konu_oku(bigint, int, text);
create function public.konu_oku(hangi bigint, atla int default 0, dizi text default 'eski') returns json language sql stable security definer set search_path = '' as $$
  with k as (select * from public.gonderi where id = hangi and ust is null and public.gonderi_gorunur(id)), b as (select auth.uid() as id, public.forum_taban(auth.uid()) as tb),
  y as materialized (select x.id, x.t, row_number() over (order by x.id) - 1 as no from public.gonderi x where x.ust = hangi and exists (select 1 from k) and public.gonderi_gorunur(x.id)),
  z as (select y.id, y.no, row_number() over (order by case when dizi = 'begeni' then (select count(*) from public.gonderi_begeni t where t.gonderi = y.id and not public.yasakli(t.uye)) end desc, case when dizi = 'yeni' then y.id end desc, y.id) - 1 as sr from y),
  s as materialized (select g.*, z.no, z.sr from z join public.gonderi g on g.id = z.id where z.sr >= greatest(atla, 0) and z.sr < greatest(atla, 0) + 20),
  w as (select uye from s union select uye from k)
  select case when exists (select 1 from k) then json_build_object(
    'konu', (select public.gonderi_json(g)::jsonb || jsonb_build_object('baslik', k.baslik, 'bolum', k.bolum, 'oyun', k.oyun, 'oyun_ad', k.oyun_ad, 'secenek', k.secenek, 'sabit', k.sabit, 'kilitli', k.kilitli, 'etiket', k.etiket, 'puan', k.puan, 'arti', k.arti, 'eksi', k.eksi,
        'oylar', case when k.secenek is not null then (select jsonb_agg(c order by n) from (select n, count(o.uye) as c from generate_series(0, cardinality(k.secenek) - 1) n left join public.gonderi_oy o on o.gonderi = k.id and n = any (coalesce(o.nolar, array[o.no])) and not public.yasakli(o.uye) group by n) z) end,
        'oyum', (select o.no from public.gonderi_oy o, b where o.gonderi = k.id and o.uye = b.id), 'oylarim', (select to_jsonb(coalesce(o.nolar, array[o.no])) from public.gonderi_oy o, b where o.gonderi = k.id and o.uye = b.id),
        'sonid', (select max(y.id) from y), 'oyveren', case when k.secenek is not null then (select count(*) from public.gonderi_oy o where o.gonderi = k.id and not public.yasakli(o.uye)) end, 'coklu', k.anket_cok, 'bitis', k.anket_bit, 'degisir', k.anket_deg,
        'yanit', (select count(*) from y), 'bakma', coalesce((select v.n from public.konu_bakis v where v.konu = k.id), 0),
        'izliyor', exists (select 1 from public.konu_izle i, b where i.konu = k.id and i.uye = b.id and i.acik),
        'ilk', (select min(y.no) from y, b where b.id is not null and y.t > b.tb and y.t > coalesce((select o.t from public.konu_okuma o where o.konu = k.id and o.uye = b.id), '-infinity')),
        'cozum', (select jsonb_build_object('id', c.id, 'ad', u.ad, 'uye', c.uye, 'metin', left(c.metin, 600), 't', c.t, 'sira', y.no) from y join public.gonderi c on c.id = y.id join public.uyeler u on u.id = c.uye where c.id = k.cozum))
      from k join public.gonderi g on g.id = k.id),
    'yanit', (select coalesce(json_agg(public.gonderi_json(g)::jsonb || jsonb_build_object('no', s.no) order by s.sr), '[]') from s join public.gonderi g on g.id = s.id),
    'yazan', (select coalesce(json_object_agg(u.id, json_build_object('olus', u.olus, 'mesaj', (select count(*) from public.gonderi x where x.uye = u.id and public.gonderi_gorunur(x.id) and (x.ust is null or public.gonderi_gorunur(x.ust))),
        'tepki', (select count(*) from public.gonderi_begeni t join public.gonderi x on x.id = t.gonderi where x.uye = u.id and t.uye <> u.id and public.gonderi_gorunur(x.id)),
        'cozum', (select count(*) from public.gonderi c join public.gonderi x on x.id = c.cozum where x.uye = u.id and c.uye <> u.id and public.gonderi_gorunur(x.id)), 'imza', (select i.metin from public.imza i where i.uye = u.id))), '{}')
      from w join public.uyeler u on u.id = w.uye)) end $$;

-- Canlı konu: birkaç saniyede bir sorulur. Yeni yanıt sayısını ve şu an yazanları verir. yazan doluysa soran üyenin yazdığını ya da bıraktığını da kaydeder
create or replace function public.konu_canli(hangi bigint, sonki bigint default 0, yazan boolean default null) returns json language plpgsql volatile security definer set search_path = '' as $$
declare b uuid := case when public.iki_adim() then auth.uid() end; begin
  if not public.gonderi_gorunur(hangi) then return null; end if;
  if b is not null and yazan is not null and not public.yasakli(b) and exists (select 1 from public.uyeler u where u.id = b) then
    if yazan and not exists (select 1 from public.varlik v where v.uye = b and v.gizli) and exists (select 1 from public.gonderi g where g.id = hangi and g.ust is null and (not g.kilitli or public.mod_mi())) then
      insert into public.yaziyor (uye, konu) values (b, hangi) on conflict (uye) do update set konu = excluded.konu, t = now();
    else delete from public.yaziyor y where y.uye = b; end if;
  end if;
  return json_build_object(
    'yeni', (select count(*) from public.gonderi g where g.ust = hangi and g.id > sonki and public.gonderi_gorunur(g.id)),
    'yazan', (select coalesce(json_agg(q.ad), '[]') from (select u.ad from public.yaziyor y join public.uyeler u on u.id = y.uye where y.konu = hangi and y.t > now() - interval '10 seconds' and y.uye is distinct from auth.uid() and not public.yasakli(y.uye)
      and not exists (select 1 from public.engel e where (e.uye = auth.uid() and e.kimi = y.uye) or (e.uye = y.uye and e.kimi = auth.uid())) order by y.t desc limit 4) q)); end $$;

-- Konu önizlemesi: başlığın üstünde bekleyince açılan küçük kart
create or replace function public.konu_onizle(hangi bigint) returns json language sql stable security definer set search_path = '' as $$
  select json_build_object('id', g.id, 'uye', g.uye, 'ad', u.ad, 'baslik', g.baslik, 'bolum', g.bolum, 'etiket', g.etiket, 'puan', g.puan, 'oyun', g.oyun, 'oyun_ad', g.oyun_ad, 'metin', left(g.metin, 700), 'uzun', length(g.metin) > 700, 't', g.t, 'secenek', g.secenek,
    'yanit', (select count(*) from public.gonderi y where y.ust = g.id and public.gonderi_gorunur(y.id)), 'tepki', (select count(*) from public.gonderi_begeni t where t.gonderi = g.id and not public.yasakli(t.uye)),
    'son', (select json_build_object('ad', w.ad, 'uye', y.uye, 't', y.t, 'metin', left(y.metin, 220)) from public.gonderi y join public.uyeler w on w.id = y.uye where y.ust = g.id and public.gonderi_gorunur(y.id) order by y.id desc limit 1))
  from public.gonderi g join public.uyeler u on u.id = g.uye where g.id = hangi and g.ust is null and public.gonderi_gorunur(g.id) $$;

-- ---- Neler yeni: bütün bölümlerdeki son yazılar tek sırada. ne: konu, yanit ya da boş
create or replace function public.forum_akis(once bigint default null, ne text default null) returns json language sql stable security definer set search_path = '' as $$
  with s as materialized (select g.*, k.id as kid, k.baslik as kbaslik, k.bolum as kbolum, k.etiket as ketiket, k.oyun_ad as koyun from public.gonderi g join public.gonderi k on k.id = coalesce(g.ust, g.id)
    where (once is null or g.id < once) and (ne is null or (ne = 'konu') = (g.ust is null)) and public.gonderi_gorunur(g.id) and (g.ust is null or public.gonderi_gorunur(k.id)) order by g.id desc limit 21)
  select json_build_object('daha', (select count(*) > 20 from s), 'l', (select coalesce(json_agg(json_build_object('id', s.id, 'uye', s.uye, 'ad', u.ad, 'konu', s.kid, 'baslik', s.kbaslik, 'bolum', s.kbolum, 'etiket', s.ketiket, 'oyun_ad', s.koyun, 'yanit', s.ust is not null, 't', s.t, 'ozet', left(s.metin, 320),
      'tepki', (select count(*) from public.gonderi_begeni t where t.gonderi = s.id and not public.yasakli(t.uye)),
      'sira', case when s.ust is not null then (select count(*) from public.gonderi y where y.ust = s.ust and y.id < s.id and public.gonderi_gorunur(y.id)) end) order by s.id desc), '[]')
    from (select * from s order by id desc limit 20) s join public.uyeler u on u.id = s.uye)) $$;
create or replace function public.forum_akis_say(sonki bigint, ne text default null) returns bigint language sql stable security definer set search_path = '' as $$
  select count(*) from (select 1 from public.gonderi g where g.id > sonki and g.uye is distinct from auth.uid() and (ne is null or (ne = 'konu') = (g.ust is null)) and public.gonderi_gorunur(g.id) and (g.ust is null or public.gonderi_gorunur(g.ust)) limit 99) q $$;

-- ---- Oyunların forum sayfası: o oyunun konuları, yanıtları, incelemelerin ortalaması ve puan dağılımı
create or replace function public.oyun_forum(hangi text) returns json language sql stable security definer set search_path = '' as $$
  with k as materialized (select g.* from public.gonderi g where g.oyun = hangi and g.ust is null and public.gonderi_gorunur(g.id)),
  p as (select distinct on (k.uye) k.puan from k where k.etiket = 'inceleme' and k.puan is not null order by k.uye, k.id desc)
  select json_build_object('ad', (select k.oyun_ad from k where k.oyun_ad is not null order by k.id desc limit 1), 'konu', (select count(*) from k), 'yanit', (select count(*) from k join public.gonderi y on y.ust = k.id where public.gonderi_gorunur(y.id)),
    'yazan', (select count(distinct q.uye) from (select k.uye from k union all select y.uye from k join public.gonderi y on y.ust = k.id where public.gonderi_gorunur(y.id)) q where q.uye <> public.site_uye()),
    'inceleme', (select count(*) from k where k.etiket = 'inceleme'), 'soru', (select count(*) from k where k.etiket = 'soru'), 'cozulen', (select count(*) from k where k.etiket = 'soru' and k.cozum is not null), 'rehber', (select count(*) from k where k.etiket = 'rehber'),
    'puan_n', (select count(*) from p), 'puan', (select round(avg(p.puan), 1) from p), 'dagilim', (select json_agg(q.n order by q.i) from (select i, (select count(*) from p where p.puan = i) as n from generate_series(1, 10) i) q)) $$;
-- En çok konuşulan oyunlar
create or replace function public.forum_oyunlar() returns json language sql stable security definer set search_path = '' as $$
  with k as materialized (select g.id, g.oyun, g.oyun_ad, g.son, g.puan, g.etiket from public.gonderi g where g.ust is null and g.oyun is not null and public.gonderi_gorunur(g.id)),
  q as (select k.oyun, (array_agg(k.oyun_ad order by k.id desc) filter (where k.oyun_ad is not null))[1] as ad, count(*) as konu, max(k.son) as son, round(avg(k.puan) filter (where k.etiket = 'inceleme'), 1) as puan,
    sum((select count(*) from public.gonderi y where y.ust = k.id and public.gonderi_gorunur(y.id))) as yanit from k group by k.oyun)
  select coalesce(json_agg(json_build_object('oyun', q.oyun, 'ad', q.ad, 'konu', q.konu, 'yanit', q.yanit, 'puan', q.puan) order by q.konu * 2 + q.yanit desc, q.son desc), '[]') from (select * from q where q.ad is not null order by q.konu * 2 + q.yanit desc, q.son desc limit 12) q $$;

-- ---- Kupalar: sayılar her seferinde gerçek kayıtlardan çıkar, ayrı yerde tutulmaz
create or replace function public.forum_kupa(kimler uuid[]) returns table (id uuid, konu bigint, yanit bigint, tepki bigint, cozum bigint, inceleme bigint, rehber bigint, soru bigint, enyanit bigint, entepki bigint, haftalik bigint, tepkiverdi bigint, oy bigint)
language sql stable security definer set search_path = '' as $$
  select u.id, a.konu, a.yanit, a.tepki, (select count(*) from public.gonderi x join public.gonderi c on c.id = x.cozum where c.uye = u.id and x.uye <> u.id and public.gonderi_gorunur(c.id) and public.gonderi_gorunur(x.id)),
    a.inceleme, a.rehber, a.soru, a.enyanit, a.entepki,
    (select count(distinct s.konu) from public.site_konu s join public.gonderi y on y.ust = s.konu and y.uye = u.id where s.anahtar like 'hafta-%' and public.gonderi_gorunur(y.id)),
    (select count(*) from public.gonderi_begeni t join public.gonderi x on x.id = t.gonderi where t.uye = u.id and x.uye <> u.id), (select count(*) from public.gonderi_oy o where o.uye = u.id)
  from public.uyeler u, lateral (select count(*) filter (where z.ust is null) as konu, count(*) filter (where z.ust is not null) as yanit, coalesce(sum(z.tp), 0)::bigint as tepki, count(*) filter (where z.etiket = 'inceleme') as inceleme,
      count(*) filter (where z.etiket = 'rehber') as rehber, count(*) filter (where z.etiket = 'soru') as soru, coalesce(max(z.ys), 0) as enyanit, coalesce(max(z.tp), 0) as entepki
    from (select g.ust, g.etiket, (select count(*) from public.gonderi_begeni t where t.gonderi = g.id and t.uye <> g.uye) as tp,
        case when g.ust is null then (select count(distinct y.uye) from public.gonderi y where y.ust = g.id and y.uye <> g.uye and public.gonderi_gorunur(y.id)) end as ys
      from public.gonderi g where g.uye = u.id and public.gonderi_gorunur(g.id) and (g.ust is null or public.gonderi_gorunur(g.ust))) z) a
  where u.id = any (kimler[1:60]) and u.id <> public.site_uye() and (not public.yasakli(u.id) or public.yonetici_mi()) $$;
-- Ayın yardımseverleri: çözüm seçilen yanıt 10, "Faydalı" tepkisi 3, yardım bölümünde ya da soru konusunda başkasına yazılan yanıt 1 puan (günde en çok 10). geri: kaç ay önce
create or replace function public.forum_siralama(geri int default 0) returns json language sql stable security definer set search_path = '' as $$
  with a as (select date_trunc('month', now() at time zone 'Europe/Istanbul') - make_interval(months => least(greatest(geri, 0), 24)) as b), z as (select a.b, a.b at time zone 'Europe/Istanbul' as t1, (a.b + interval '1 month') at time zone 'Europe/Istanbul' as t2 from a),
  c as (select y.uye, count(*) as n from z, public.gonderi k join public.gonderi y on y.id = k.cozum where k.cozum_t >= z.t1 and k.cozum_t < z.t2 and y.uye <> k.uye and public.gonderi_gorunur(y.id) and public.gonderi_gorunur(k.id) group by 1),
  f as (select g.uye, count(*) as n from z, public.gonderi_begeni t join public.gonderi g on g.id = t.gonderi where t.t >= z.t1 and t.t < z.t2 and t.tur = 5 and t.uye <> g.uye and not public.yasakli(t.uye) and public.gonderi_gorunur(g.id) group by 1),
  y as (select q.uye, sum(q.n)::bigint as n, sum(least(q.n, 10))::bigint as p from (select g.uye, (g.t at time zone 'Europe/Istanbul')::date as gun, count(*) as n from z, public.gonderi g join public.gonderi k on k.id = g.ust where g.t >= z.t1 and g.t < z.t2 and k.uye <> g.uye and (k.bolum = 'yardim' or k.etiket = 'soru')
    and public.gonderi_gorunur(g.id) and public.gonderi_gorunur(k.id) group by 1, 2) q group by 1),
  s as (select u.id, u.ad, coalesce(c.n, 0) as cozum, coalesce(f.n, 0) as faydali, coalesce(y.n, 0) as yanit, coalesce(c.n, 0) * 10 + coalesce(f.n, 0) * 3 + coalesce(y.p, 0) as puan from public.uyeler u left join c on c.uye = u.id left join f on f.uye = u.id left join y on y.uye = u.id
    where u.id <> public.site_uye() and not public.yasakli(u.id) and (c.n is not null or f.n is not null or y.n is not null)),
  r as (select s.*, rank() over (order by s.puan desc, s.cozum desc, s.faydali desc) as yer from s)
  select json_build_object('ay', (select to_char(z.b, 'YYYY-MM') from z), 'n', (select count(*) from r), 'l', (select coalesce(json_agg(json_build_object('id', q.id, 'ad', q.ad, 'cozum', q.cozum, 'faydali', q.faydali, 'yanit', q.yanit, 'puan', q.puan, 'yer', q.yer) order by q.yer, q.ad), '[]') from (select * from r order by yer, ad limit 20) q),
    'ben', (select json_build_object('yer', r.yer, 'puan', r.puan) from r where r.id = auth.uid())) $$;

-- ---- Kendiliğinden açılan konular. Sitenin yarım saatlik yayın işi ve forumu açan ziyaretçi çağırır; her konu en çok bir kez açılır, çağıran hiçbir şey belirleyemez
create or replace function public.site_konu_ac(k text, bas text, yazi text, bol text, et text default null, oy text default null, oy_ad text default null, sec text[] default null) returns bigint language plpgsql security definer set search_path = '' as $$
declare n bigint; begin
  insert into public.site_konu (anahtar) values (k) on conflict do nothing; if not found then return null; end if;
  insert into public.gonderi (uye, baslik, metin, bolum, etiket, oyun, oyun_ad, secenek, onayli) values (public.site_uye(), left(bas, 120), yazi, bol, et, oy, oy_ad, sec, true) returning id into n;
  update public.site_konu set konu = n where anahtar = k; return n; end $$;
create or replace function public.forum_otomatik() returns int language plpgsql volatile security definer set search_path = '' as $$
declare z timestamp := now() at time zone 'Europe/Istanbul'; p date := date_trunc('week', z)::date; h text := to_char(z, 'IYYY-IW'); i int := to_char(z, 'IW')::int; ac int := 0; e public.site_konu; r extensions.http_response; j jsonb; x record; bas text; yazi text;
  ay text[] := array['Ocak','Şubat','Mart','Nisan','Mayıs','Haziran','Temmuz','Ağustos','Eylül','Ekim','Kasım','Aralık']; s date := p + 6; begin
  if not pg_try_advisory_xact_lock(7203118) then return 0; end if;
  -- Haftalık sohbet. Geçen haftaki konuya kimse yazmadıysa yenisi açılmaz, o konu bu haftaya taşınır: forum boş konularla dolmaz
  if not exists (select 1 from public.site_konu k where k.anahtar = 'hafta-' || h) then
    bas := 'Bu hafta ne oynuyorsun? (' || extract(day from p)::int || case when extract(month from p) <> extract(month from s) then ' ' || ay[extract(month from p)::int] else '' end || ' - ' || extract(day from s)::int || ' ' || ay[extract(month from s)::int] || ')';
    yazi := (array['Haftanın sohbet konusu açıldı. Şu an elinde hangi oyun var, nasıl gidiyor?', 'Yeni hafta, yeni oyunlar. Bu hafta neye başladın, neyi bitirdin, neyi yarım bıraktın?', 'Bu hafta ekran başında ne var? Oynadığını yaz, belki birinin sıradaki oyunu olur.', 'Haftalık sohbet: Ne oynuyorsun, kaç saattir oynuyorsun, tavsiye eder misin?'])[i % 4 + 1]
      || E'\n\n- Şu an oynadığın\n- Bu hafta bitirdiğin\n- Sırada bekleyen\n\n*Bu konu her pazartesi kendiliğinden açılır.*';
    select k.* into e from public.site_konu k where k.anahtar like 'hafta-%' order by k.t desc limit 1;
    if e.konu is not null and exists (select 1 from public.gonderi g where g.id = e.konu and not g.kilitli) and not exists (select 1 from public.gonderi y where y.ust = e.konu) then
      update public.site_konu set anahtar = 'hafta-' || h, t = now() where anahtar = e.anahtar;
      update public.gonderi set baslik = bas, metin = yazi, t = now(), son = now() where id = e.konu; delete from public.gonderi_eski where gonderi = e.konu;
    else perform public.site_konu_ac('hafta-' || h, bas, yazi, 'genel', 'tartisma'); ac := ac + 1; end if;
  end if;
  -- Beklenen bir oyun çıkınca sohbet konusu: günde en çok 1, haftada en çok 3. Çıkışlar sitenin kendi haber dosyasından okunur, altı saatte bir bakılır
  if coalesce((select w.t from public.site_is w where w.ad = 'cikis'), '-infinity') < now() - interval '6 hours' then
    insert into public.site_is (ad) values ('cikis') on conflict (ad) do update set t = now();
    begin
      perform extensions.http_set_curlopt('CURLOPT_TIMEOUT_MS', '4000');
      r := extensions.http(('GET', 'https://gamerack.org/haber.json', array[extensions.http_header('User-Agent', 'Gamerack/1.0 (+https://gamerack.org)')], null, null)::extensions.http_request);
      if r.status = 200 then j := r.content::jsonb -> 'h'; end if;
    exception when others then j := null; end;
    if jsonb_typeof(j) = 'array' and not exists (select 1 from public.site_konu k where k.anahtar like 'cikis-%' and k.t > now() - interval '20 hours') and (select count(*) from public.site_konu k where k.anahtar like 'cikis-%' and k.t > now() - interval '7 days') < 3 then
      for x in select q.g, q.n from (select a ->> 'g' as g, btrim(regexp_replace(a ->> 'n', '[\[\]|[:cntrl:]]', ' ', 'g')) as n, case when a ->> 'p' ~ '^\d{1,9}$' then (a ->> 'p')::int else 0 end + 1000 * (select count(*) from public.takip t where t.oyun = a ->> 'g') as onem
          from jsonb_array_elements(j) a where a ->> 'k' = 'c' and a ->> 't' ~ '^\d{9,11}$' and (a ->> 't')::bigint between extract(epoch from now()) - 3 * 86400 and extract(epoch from now())) q
        where q.g ~ '^[a-z0-9-]{1,64}$' and length(q.n) between 1 and 160 and q.onem >= 1900 and not exists (select 1 from public.site_konu k where k.anahtar = 'cikis-' || q.g) order by q.onem desc limit 1 loop
        perform public.site_konu_ac('cikis-' || x.g, left(x.n, 80) || ' çıktı, ilk izlenimin ne?', left(x.n, 160) || E' artık oynanabiliyor. İlk izlenimini, takıldığın yeri ya da almaya değer bulup bulmadığını buraya yaz. Sürpriz bozan şeyleri spoiler olarak gizlemeyi unutma.\n\n*Bu konu, beklenen bir oyun çıkınca kendiliğinden açılır.*',
          'oyun', 'tartisma', x.g, x.n, array['Oynuyorum', 'Alacağım', 'İndirim bekliyorum', 'İlgimi çekmedi']); ac := ac + 1; end loop;
    end if;
  end if;
  return ac; end $$;

-- ---- Site hesabı üye sayılmaz: topluluk özetinde ve üye aramasında görünmez
create or replace function public.topluluk_ozet() returns json language sql stable security definer set search_path = '' as $$
  with v as (select v.uye, u.ad, v.t from public.varlik v join public.uyeler u on u.id = v.uye where v.t > now() - interval '24 hours' and public.varlik_gorunur(v.uye)),
    g as (select g.id, g.uye from public.gonderi g where g.t > now() - interval '30 days' and g.uye <> public.site_uye() and public.gonderi_gorunur(g.id)),
    a as (select g.uye, count(*) yazi, coalesce(sum((select count(*) from public.gonderi_begeni b where b.gonderi = g.id and b.uye <> g.uye)), 0) begeni from g group by g.uye)
  select json_build_object(
    'simdi', (select coalesce(json_agg(json_build_object('id', q.uye, 'ad', q.ad) order by q.t desc), '[]') from (select * from v where t > now() - interval '5 minutes' order by t desc limit 40) q),
    'simdi_n', (select count(*) from v where t > now() - interval '5 minutes'),
    'gun', (select coalesce(json_agg(json_build_object('id', q.uye, 'ad', q.ad) order by q.t desc), '[]') from (select * from v where t <= now() - interval '5 minutes' order by t desc limit 20) q),
    'gun_n', (select count(*) from v),
    'aktif', (select coalesce(json_agg(json_build_object('id', q.uye, 'ad', q.ad, 'yazi', q.yazi, 'begeni', q.begeni) order by q.puan desc, q.ad), '[]')
      from (select a.*, u.ad, a.yazi * 2 + a.begeni as puan from a join public.uyeler u on u.id = a.uye order by puan desc, u.ad limit 5) q),
    'uye', (select count(*) from public.uyeler u where u.id <> public.site_uye() and not public.yasakli(u.id)),
    'yeni', (select json_build_object('id', u.id, 'ad', u.ad) from public.uyeler u where u.id <> public.site_uye() and not public.yasakli(u.id) order by u.olus desc limit 1)) $$;
create or replace function public.uye_liste(ara text default '', atla int default 0, kim text default null)
returns table (id uuid, ad text, acik boolean, olus timestamptz, oyun bigint, saat numeric, tur int[], kapak text[])
language sql stable security invoker set search_path = '' as $$
  select u.id, u.ad, u.acik, u.olus, coalesce(k.n, 0), coalesce(k.h, 0), k.y, k.o
  from public.uyeler u
  left join lateral (
    select count(*) n,
      sum(case when jsonb_typeof(x.v -> 'h') = 'number' then least((x.v ->> 'h')::numeric, 99999) else 0 end) h,
      (select array_agg(q.i) from (select e.i::int i from public.kutuphane z,
          jsonb_array_elements_text(case when jsonb_typeof(z.v -> 'y') = 'array' then z.v -> 'y' else '[]' end) e(i)
          where z.uye = u.id and e.i ~ '^\d{1,2}$' group by 1 order by count(*) desc, 1 limit 3) q) y,
      (select array_agg(w.oyun) from (select z.oyun from public.kutuphane z where z.uye = u.id
          order by case when jsonb_typeof(z.v -> 's') = 'number' then (z.v ->> 's')::numeric else 0 end desc,
          case when jsonb_typeof(z.v -> 'h') = 'number' then (z.v ->> 'h')::numeric else 0 end desc limit 4) w) o
    from public.kutuphane x where x.uye = u.id
  ) k on true
  where case when kim is not null then public.ad_kok(u.ad) = public.ad_kok(kim)
    else strpos(public.ad_kok(u.ad), public.ad_kok(ara)) > 0 and u.id <> public.site_uye() end
  order by coalesce(k.n, 0) desc, u.olus
  offset greatest(atla, 0) limit 24 $$;

-- İzinler: okumak serbest, yazmak giriş ister; iç işlevler dışarıya kapalı
do $$ declare f regprocedure; begin
  for f in select p.oid::regprocedure from pg_proc p where p.pronamespace = 'public'::regnamespace and p.proname in ('konu_ac','anket_ver','gonderi_oyla','anket_bitir') loop
    execute format('revoke all on function %s from public, anon', f); execute format('grant execute on function %s to authenticated', f); end loop;
  for f in select p.oid::regprocedure from pg_proc p where p.pronamespace = 'public'::regnamespace and p.proname in ('site_uye','konu_oku','konu_canli','konu_onizle','forum_akis','forum_akis_say','oyun_forum','forum_oyunlar','forum_kupa','forum_siralama','forum_otomatik','topluluk_ozet','uye_liste') loop
    execute format('revoke all on function %s from public', f); execute format('grant execute on function %s to anon, authenticated', f); end loop;
  for f in select p.oid::regprocedure from pg_proc p where p.pronamespace = 'public'::regnamespace and p.proname in ('site_konu_ac','ad_denet') loop
    execute format('revoke all on function %s from public, anon, authenticated', f); end loop; end $$;
select public.forum_otomatik();
notify pgrst, 'reload schema';

-- Denetim: durum sütununda FORUM 4 KURULDU yazmalı, iki sayı da 0 olmalı
select case when to_regprocedure('public.konu_oku(bigint,integer,text)') is not null and exists (select 1 from public.site_konu k where k.anahtar like 'hafta-%') and exists (select 1 from public.uyeler u where u.id = public.site_uye()) then 'FORUM 4 KURULDU' else 'EKSIK' end as durum,
  (select count(*) from pg_class where relnamespace = 'public'::regnamespace and relkind = 'r' and not relrowsecurity) as korumasiz_tablo,
  (select count(*) from pg_proc where pronamespace = 'public'::regnamespace and prosecdef and proconfig is null) as acik_islev;
