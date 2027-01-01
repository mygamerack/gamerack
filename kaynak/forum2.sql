-- Gamerack: forumun ikinci bölümü (etiket, çözüm, tepkiler, konu ve bölüm takibi, okunmamışlar, bahsetme, kaydetme, imza, görüntülenme, sayfalar). vitrin.sql'den sonra, Supabase SQL Editor'e bütünüyle yapıştırılıp çalıştırılır.
-- Yeniden çalıştırmak zarar vermez; var olan konu, yanıt ve beğeniler kalır. Tablolara doğrudan erişim yoktur; her iş aşağıdaki denetimli işlevlerden geçer.

alter table public.gonderi add column if not exists etiket text check (etiket in ('soru','tartisma','rehber','inceleme','duyuru')),
  add column if not exists cozum bigint references public.gonderi on delete set null, add column if not exists cozum_t timestamptz;
create index if not exists gonderi_cozum on public.gonderi (cozum) where cozum is not null;
-- tur: 0 beğendim, 1 sevdim, 2 güldüm, 3 şaşırdım, 4 üzüldüm, 5 faydalı. Eski beğenilerin zamanı boş kalır: bildirim sayılmaz ve kimin verdiği gösterilmez, yalnız sayıya girer
alter table public.gonderi_begeni add column if not exists tur smallint not null default 0 check (tur between 0 and 5);
alter table public.gonderi_begeni add column if not exists t timestamptz;
alter table public.gonderi_begeni alter column t set default now();
create table if not exists public.konu_izle (konu bigint not null references public.gonderi on delete cascade, uye uuid not null references public.uyeler on delete cascade, acik boolean not null default true, t timestamptz not null default now(), primary key (konu, uye));
create index if not exists konu_izle_uye on public.konu_izle (uye);
create table if not exists public.bolum_izle (uye uuid not null references public.uyeler on delete cascade, bolum text not null check (bolum in ('genel','oyun','oneri','haber','yardim','site')), t timestamptz not null default now(), primary key (uye, bolum));
create table if not exists public.konu_okuma (konu bigint not null references public.gonderi on delete cascade, uye uuid not null references public.uyeler on delete cascade, t timestamptz not null, primary key (konu, uye));
create index if not exists konu_okuma_uye on public.konu_okuma (uye);
create table if not exists public.forum_okuma (uye uuid primary key references public.uyeler on delete cascade, t timestamptz not null default now());
create table if not exists public.gonderi_kayit (gonderi bigint not null references public.gonderi on delete cascade, uye uuid not null references public.uyeler on delete cascade, t timestamptz not null default now(), primary key (gonderi, uye));
create index if not exists gonderi_kayit_uye on public.gonderi_kayit (uye, t desc);
create table if not exists public.gonderi_bahis (gonderi bigint not null references public.gonderi on delete cascade, uye uuid not null references public.uyeler on delete cascade, primary key (gonderi, uye));
create index if not exists gonderi_bahis_uye on public.gonderi_bahis (uye);
create table if not exists public.imza (uye uuid primary key references public.uyeler on delete cascade, metin text not null check (length(metin) between 1 and 200));
create table if not exists public.konu_bakis (konu bigint primary key references public.gonderi on delete cascade, n int not null default 0, t timestamptz not null default now());
do $$ declare x text; begin
  foreach x in array array['konu_izle','bolum_izle','konu_okuma','forum_okuma','gonderi_kayit','gonderi_bahis','imza','konu_bakis'] loop
    execute format('alter table public.%I enable row level security', x);
    execute format('revoke all on public.%I from anon, authenticated', x);
  end loop; end $$;
-- Herkes kendi açtığı konuyu baştan takip eder
insert into public.konu_izle (konu, uye, t) select g.id, g.uye, g.t from public.gonderi g where g.ust is null on conflict do nothing;

-- Yazı gelince: yazan konuyu takibe alır ve okumuş sayılır, @ad ile anılanlar yazılır (bir yazıda en çok 10 kişi)
create or replace function public.gonderi_ardi() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if tg_op = 'INSERT' then
    insert into public.konu_izle (konu, uye) values (coalesce(new.ust, new.id), new.uye) on conflict do nothing;
    insert into public.konu_okuma (konu, uye, t) values (coalesce(new.ust, new.id), new.uye, new.t) on conflict (konu, uye) do update set t = greatest(public.konu_okuma.t, excluded.t);
  else delete from public.gonderi_bahis b using public.uyeler u where b.gonderi = new.id and u.id = b.uye and strpos(new.metin, '@' || u.ad) = 0; end if;
  insert into public.gonderi_bahis (gonderi, uye) select new.id, u.id from (select distinct m[1] as ad from regexp_matches(new.metin, '(?:^|[^A-Za-z0-9_@])@([A-Za-z0-9_çğıöşüÇĞİÖŞÜ]{3,20})', 'g') m limit 10) q
    join public.uyeler u on u.ad = q.ad where u.id <> new.uye on conflict do nothing;
  return null; end $$;
drop trigger if exists gonderi_ardi on public.gonderi;
create trigger gonderi_ardi after insert or update of metin on public.gonderi for each row execute function public.gonderi_ardi();

-- Bu andan eski konular okunmuş sayılır: son 30 gün, üyelik günü ve "hepsini okundu say" zamanının en yenisi
create or replace function public.forum_taban(b uuid) returns timestamptz language sql stable security definer set search_path = '' as $$
  select greatest(now() - interval '30 days', (select u.olus from public.uyeler u where u.id = b), (select o.t from public.forum_okuma o where o.uye = b)) $$;

-- Konu listesi. suz: okunmamis, izledigim, yazdigim. Sayfa 20 konu; toplam da döner
create or replace function public.forum_konular(bol text default null, sira text default 'son', aranan text default null, hangi text default null, kim text default null, atla int default 0, suz text default null, et text default null)
returns json language sql stable security definer set search_path = '' as $$
  with a as materialized (select public.duzle(left(btrim(coalesce(aranan, '')), 80)) as s, auth.uid() as b, public.forum_taban(auth.uid()) as tb),
  k as materialized (select g.*, u.ad as yazan_ad, (select count(*) from public.gonderi y where y.ust = g.id and public.gonderi_gorunur(y.id)) as ys,
      coalesce((select v.n from public.konu_bakis v where v.konu = g.id), 0) as bk,
      coalesce(a.b is not null and g.son > a.tb and g.son > coalesce((select o.t from public.konu_okuma o where o.konu = g.id and o.uye = a.b), '-infinity'), false) as yeni,
      exists (select 1 from public.konu_izle i where i.konu = g.id and i.uye = a.b and i.acik) as iz
    from a, public.gonderi g join public.uyeler u on u.id = g.uye
    where g.ust is null and (bol is null or g.bolum = bol) and (hangi is null or g.oyun = hangi) and (kim is null or u.ad = kim) and (et is null or g.etiket = et) and public.gonderi_gorunur(g.id)
      and (a.s = '' or strpos(public.duzle(g.baslik || ' ' || g.metin || ' ' || coalesce(g.oyun_ad, '')), a.s) > 0
        or exists (select 1 from public.gonderi y where y.ust = g.id and strpos(public.duzle(y.metin), a.s) > 0 and public.gonderi_gorunur(y.id)))
      and (suz is distinct from 'yazdigim' or g.uye = a.b or exists (select 1 from public.gonderi y where y.ust = g.id and y.uye = a.b))),
  f as materialized (select * from k where (sira <> 'bos' or ys = 0) and (suz is distinct from 'okunmamis' or yeni) and (suz is distinct from 'izledigim' or iz)),
  p as (select f.*, row_number() over (order by (f.sabit and sira = 'son' and (select s from a) = '' and kim is null and suz is null) desc,
      case when sira = 'cok' then f.ys end desc, case when sira = 'bak' then f.bk end desc, case when sira in ('yeni', 'bos') then f.t else f.son end desc, f.id desc) as no from f),
  s as (select * from p order by no limit 20 offset least(greatest(atla, 0), 20000))
  select json_build_object('toplam', (select count(*) from f), 'l', coalesce((select json_agg(json_build_object('id', s.id, 'uye', s.uye, 'ad', s.yazan_ad, 'baslik', s.baslik, 'bolum', s.bolum, 'oyun', s.oyun, 'oyun_ad', s.oyun_ad,
    'anketli', s.secenek is not null, 'sabit', s.sabit, 'kilitli', s.kilitli, 'etiket', s.etiket, 'cozuldu', s.cozum is not null and public.gonderi_gorunur(s.cozum), 'yanit', s.ys, 'bakma', s.bk, 'yeni', s.yeni, 'izliyor', s.iz, 't', s.t, 'son', s.son, 'son_ad', x.ad, 'son_uye', x.uye) order by s.no)
    from s left join lateral (select u.ad, y.uye from public.gonderi y join public.uyeler u on u.id = y.uye where y.ust = s.id and public.gonderi_gorunur(y.id) order by y.id desc limit 1) x on true), '[]')) $$;

-- Bölüm listesi: her bölümün konu ve mesaj sayısı, son yazı, okunmamış var mı
create or replace function public.forum_bolumler() returns json language sql stable security definer set search_path = '' as $$
  with b as (select auth.uid() as id, public.forum_taban(auth.uid()) as tb),
  k as materialized (select g.id, g.baslik, g.bolum, g.son, g.uye, g.t, (select count(*) from public.gonderi y where y.ust = g.id and public.gonderi_gorunur(y.id)) as ys,
      coalesce(b.id is not null and g.son > b.tb and g.son > coalesce((select o.t from public.konu_okuma o where o.konu = g.id and o.uye = b.id), '-infinity'), false) as yeni
    from public.gonderi g, b where g.ust is null and public.gonderi_gorunur(g.id))
  select coalesce(json_agg(json_build_object('bolum', q.bolum, 'konu', q.konu, 'mesaj', q.mesaj, 'yeni', q.yeni, 'izliyor', exists (select 1 from public.bolum_izle i, b where i.uye = b.id and i.bolum = q.bolum),
      'son', (select json_build_object('id', k.id, 'baslik', k.baslik, 't', k.son, 'sira', k.ys, 'uye', coalesce(x.uye, k.uye), 'ad', (select u.ad from public.uyeler u where u.id = coalesce(x.uye, k.uye)))
        from k left join lateral (select y.uye from public.gonderi y where y.ust = k.id and public.gonderi_gorunur(y.id) order by y.id desc limit 1) x on true where k.bolum = q.bolum order by k.son desc, k.id desc limit 1))), '[]')
  from (select z.bolum, count(k.id) as konu, coalesce(sum(k.ys + 1), 0) as mesaj, coalesce(bool_or(k.yeni), false) as yeni
    from unnest(array['genel','oyun','oneri','haber','yardim','site']) z(bolum) left join k on k.bolum = z.bolum group by z.bolum) q $$;

-- Bir yazının tepkileri: sayılar, kimin verdiği (ilk üç ad) ve senin tepkin
create or replace function public.tepki_ozet(no bigint) returns json language sql stable security definer set search_path = '' as $$
  with t as (select x.tur, x.uye, u.ad, x.t from public.gonderi_begeni x join public.uyeler u on u.id = x.uye where x.gonderi = no and not public.yasakli(x.uye))
  select json_build_object('n', (select count(*) from t), 'turler', (select coalesce(json_agg(q.tur order by q.c desc, q.tur), '[]') from (select tur, count(*) as c from t group by tur) q),
    'adlar', (select coalesce(json_agg(q.ad), '[]') from (select ad from t where t.t is not null or uye = auth.uid() order by (uye = auth.uid()) desc nulls last, t desc nulls last limit 3) q), 'benim', (select tur from t where uye = auth.uid())) $$;
create or replace function public.gonderi_json(g public.gonderi) returns json language sql stable security definer set search_path = '' as $$
  select json_build_object('id', g.id, 'uye', g.uye, 'ad', (select u.ad from public.uyeler u where u.id = g.uye), 'metin', g.metin, 't', g.t, 'duzenli', g.duzenli, 'tepki', public.tepki_ozet(g.id),
    'kayitli', exists (select 1 from public.gonderi_kayit k where k.gonderi = g.id and k.uye = auth.uid()),
    'bahis', (select coalesce(json_agg(u.ad), '[]') from public.gonderi_bahis b join public.uyeler u on u.id = b.uye where b.gonderi = g.id),
    'alinti', a.id, 'alinti_ad', (select u.ad from public.uyeler u where u.id = a.uye), 'alinti_metin', left(a.metin, 400),
    'alinti_sira', case when a.ust is not null then (select count(*) from public.gonderi y where y.ust = a.ust and y.id < a.id and public.gonderi_gorunur(y.id)) end)
  from (select 1) q left join public.gonderi a on a.id = g.alinti and public.gonderi_gorunur(a.id) $$;

-- Bir konunun bir sayfası (20 yanıt) ve o sayfada yazanların bilgisi. ilk: okunmamış ilk yanıtın sırası
create or replace function public.konu_oku(hangi bigint, atla int default 0) returns json language sql stable security definer set search_path = '' as $$
  with k as (select * from public.gonderi where id = hangi and ust is null and public.gonderi_gorunur(id)), b as (select auth.uid() as id, public.forum_taban(auth.uid()) as tb),
  y as materialized (select x.id, x.t, row_number() over (order by x.id) - 1 as no from public.gonderi x where x.ust = hangi and exists (select 1 from k) and public.gonderi_gorunur(x.id)),
  s as materialized (select g.*, y.no from y join public.gonderi g on g.id = y.id where y.no >= greatest(atla, 0) and y.no < greatest(atla, 0) + 20),
  w as (select uye from s union select uye from k)
  select case when exists (select 1 from k) then json_build_object(
    'konu', (select public.gonderi_json(g)::jsonb || jsonb_build_object('baslik', k.baslik, 'bolum', k.bolum, 'oyun', k.oyun, 'oyun_ad', k.oyun_ad, 'secenek', k.secenek, 'sabit', k.sabit, 'kilitli', k.kilitli, 'etiket', k.etiket,
        'oylar', case when k.secenek is not null then (select jsonb_agg(c order by n) from (select n, count(o.uye) as c from generate_series(0, cardinality(k.secenek) - 1) n left join public.gonderi_oy o on o.gonderi = k.id and o.no = n and not public.yasakli(o.uye) group by n) z) end,
        'oyum', (select o.no from public.gonderi_oy o, b where o.gonderi = k.id and o.uye = b.id), 'yanit', (select count(*) from y), 'bakma', coalesce((select v.n from public.konu_bakis v where v.konu = k.id), 0),
        'izliyor', exists (select 1 from public.konu_izle i, b where i.konu = k.id and i.uye = b.id and i.acik),
        'ilk', (select min(y.no) from y, b where b.id is not null and y.t > b.tb and y.t > coalesce((select o.t from public.konu_okuma o where o.konu = k.id and o.uye = b.id), '-infinity')),
        'cozum', (select jsonb_build_object('id', c.id, 'ad', u.ad, 'uye', c.uye, 'metin', left(c.metin, 600), 't', c.t, 'sira', y.no) from y join public.gonderi c on c.id = y.id join public.uyeler u on u.id = c.uye where c.id = k.cozum))
      from k join public.gonderi g on g.id = k.id),
    'yanit', (select coalesce(json_agg(public.gonderi_json(g) order by s.no), '[]') from s join public.gonderi g on g.id = s.id),
    'yazan', (select coalesce(json_object_agg(u.id, json_build_object('olus', u.olus, 'mesaj', (select count(*) from public.gonderi x where x.uye = u.id and public.gonderi_gorunur(x.id) and (x.ust is null or public.gonderi_gorunur(x.ust))),
        'tepki', (select count(*) from public.gonderi_begeni t join public.gonderi x on x.id = t.gonderi where x.uye = u.id and t.uye <> u.id and public.gonderi_gorunur(x.id)),
        'cozum', (select count(*) from public.gonderi c join public.gonderi x on x.id = c.cozum where x.uye = u.id and c.uye <> u.id and public.gonderi_gorunur(x.id)), 'imza', (select i.metin from public.imza i where i.uye = u.id))), '{}')
      from w join public.uyeler u on u.id = w.uye)) end $$;
-- Bir yazının konusu ve sırası (yazı bağlantıları için)
create or replace function public.yazi_yeri(no bigint) returns json language sql stable security definer set search_path = '' as $$
  select json_build_object('konu', coalesce(g.ust, g.id), 'sira', case when g.ust is not null then (select count(*) from public.gonderi y where y.ust = g.ust and y.id < g.id and public.gonderi_gorunur(y.id)) end)
  from public.gonderi g where g.id = no and public.gonderi_gorunur(g.id) and (g.ust is null or public.gonderi_gorunur(g.ust)) $$;

-- Konu açıldı: görüntülenme artar (bir konu iki saniyede en çok bir kez, kim baktığı yazılmaz); üyeyse gördüğü son yazıya kadar okumuş sayılır
create or replace function public.konu_bak(hangi bigint, son bigint default null, say boolean default true) returns void language plpgsql security definer set search_path = '' as $$
declare b uuid := case when public.iki_adim() then auth.uid() end; z timestamptz; begin
  if not exists (select 1 from public.gonderi g where g.id = hangi and g.ust is null) or not public.gonderi_gorunur(hangi) then return; end if;
  if say then insert into public.konu_bakis as v (konu, n) values (hangi, 1) on conflict (konu) do update set n = v.n + 1, t = now() where v.t < now() - interval '2 seconds'; end if;
  if b is null or not exists (select 1 from public.uyeler u where u.id = b) then return; end if;
  select g.t into z from public.gonderi g where g.id = coalesce(konu_bak.son, hangi) and (g.id = hangi or g.ust = hangi);
  if z is not null then insert into public.konu_okuma as o (konu, uye, t) values (hangi, b, z) on conflict (konu, uye) do update set t = excluded.t where o.t < excluded.t; end if; end $$;
create or replace function public.forum_hepsi_okundu() returns void language plpgsql security definer set search_path = '' as $$
declare b uuid := public.uye_sart(); begin insert into public.forum_okuma values (b, now()) on conflict (uye) do update set t = now(); delete from public.konu_okuma where uye = b; end $$;

-- Tepki: hangi boşsa geri alınır. Kendi yazına tepki verilmez
create or replace function public.gonderi_tepki(no bigint, hangi int default null) returns json language plpgsql security definer set search_path = '' as $$
declare b uuid := public.uye_sart(); begin
  if hangi is null then delete from public.gonderi_begeni where gonderi = no and uye = b; return public.tepki_ozet(no); end if;
  if hangi not between 0 and 5 then raise exception 'gecersiz'; end if;
  if not public.gonderi_gorunur(no) or exists (select 1 from public.gonderi g where g.id = no and (g.uye = b or exists (select 1 from public.engel e where e.uye = g.uye and e.kimi = b))) then raise exception 'gonderi_yok'; end if;
  if (select count(*) from public.gonderi_begeni x where x.uye = b and x.t > now() - interval '1 hour') >= 200 then raise exception 'cok_hizli'; end if;
  insert into public.gonderi_begeni (gonderi, uye, tur) values (no, b, hangi) on conflict (gonderi, uye) do update set tur = excluded.tur, t = coalesce(public.gonderi_begeni.t, now()); return public.tepki_ozet(no); end $$;
create or replace function public.tepkiler(no bigint) returns table (uye uuid, ad text, tur smallint) language sql stable security definer set search_path = '' as $$
  select x.uye, u.ad, x.tur from public.gonderi_begeni x join public.uyeler u on u.id = x.uye where x.gonderi = no and x.t is not null and public.gonderi_gorunur(no) and not public.yasakli(x.uye) order by x.t desc nulls last limit 100 $$;

create or replace function public.konu_takip(hangi bigint, durum boolean) returns void language plpgsql security definer set search_path = '' as $$
declare b uuid := public.uye_sart(); begin
  if durum is null or not public.gonderi_gorunur(hangi) or not exists (select 1 from public.gonderi where id = hangi and ust is null) then raise exception 'gonderi_yok'; end if;
  insert into public.konu_izle (konu, uye, acik) values (hangi, b, durum) on conflict (konu, uye) do update set acik = excluded.acik, t = now(); end $$;
create or replace function public.bolum_takip(hangi text, durum boolean) returns void language plpgsql security definer set search_path = '' as $$
declare b uuid := public.uye_sart(); begin
  if durum then insert into public.bolum_izle (uye, bolum) values (b, hangi) on conflict do nothing; else delete from public.bolum_izle where uye = b and bolum = hangi; end if; end $$;
create or replace function public.gonderi_kaydet(no bigint, durum boolean) returns void language plpgsql security definer set search_path = '' as $$
declare b uuid := public.uye_sart(); begin
  if not coalesce(durum, false) then delete from public.gonderi_kayit where gonderi = no and uye = b; return; end if;
  if not public.gonderi_gorunur(no) then raise exception 'gonderi_yok'; end if;
  if (select count(*) from public.gonderi_kayit where uye = b) >= 500 then raise exception 'kayit_dolu'; end if;
  insert into public.gonderi_kayit (gonderi, uye) values (no, b) on conflict do nothing; end $$;
create or replace function public.kaydettiklerim() returns json language sql stable security definer set search_path = '' as $$
  select coalesce(json_agg(json_build_object('id', g.id, 'konu', k.id, 'baslik', k.baslik, 'ad', u.ad, 'uye', g.uye, 'ozet', left(g.metin, 220), 't', g.t, 'sira', case when g.ust is not null then (select count(*) from public.gonderi y where y.ust = g.ust and y.id < g.id and public.gonderi_gorunur(y.id)) end) order by s.t desc), '[]')
  from (select * from public.gonderi_kayit where uye = auth.uid() order by t desc limit 200) s join public.gonderi g on g.id = s.gonderi join public.gonderi k on k.id = coalesce(g.ust, g.id) join public.uyeler u on u.id = g.uye where public.gonderi_gorunur(g.id) and public.gonderi_gorunur(k.id) $$;

-- Etiket: konuyu açan ya da yönetici seçer; duyuru yalnız yöneticinindir
create or replace function public.konu_etiketle(hangi bigint, et text) returns void language plpgsql security definer set search_path = '' as $$
declare b uuid := public.uye_sart(); begin
  if et is not null and et not in ('soru','tartisma','rehber','inceleme','duyuru') or et = 'duyuru' and not public.yonetici_mi() then raise exception 'gecersiz'; end if;
  update public.gonderi set etiket = et where id = hangi and ust is null and (uye = b or public.yonetici_mi()); if not found then raise exception 'gonderi_yok'; end if; end $$;
-- Çözüm: Yardım bölümünde ya da Soru etiketli konuda, konuyu açan ya da yönetici bir yanıtı seçer. hangi boşsa kaldırılır
create or replace function public.cozum_sec(kok bigint, hangi bigint default null) returns void language plpgsql security definer set search_path = '' as $$
declare b uuid := public.uye_sart(); begin
  if hangi is not null and not exists (select 1 from public.gonderi y where y.id = hangi and y.ust = kok and public.gonderi_gorunur(y.id)) then raise exception 'gonderi_yok'; end if;
  update public.gonderi set cozum = hangi, cozum_t = case when hangi is not null then now() end where id = kok and ust is null and (uye = b or public.yonetici_mi()) and (hangi is null or bolum = 'yardim' or etiket = 'soru'); if not found then raise exception 'gonderi_yok'; end if; end $$;
create or replace function public.imzam() returns text language sql stable security definer set search_path = '' as $$ select metin from public.imza where uye = auth.uid() $$;
create or replace function public.imza_koy(yazi text) returns void language plpgsql security definer set search_path = '' as $$
declare b uuid := public.uye_sart(); begin
  yazi := regexp_replace(btrim(coalesce(yazi, ''), E' \n\r\t'), E'\n{2,}', E'\n', 'g');
  if yazi = '' then delete from public.imza where uye = b; return; end if;
  if length(yazi) > 200 or length(yazi) - length(replace(yazi, E'\n', '')) > 2 then raise exception 'gecersiz'; end if;
  insert into public.imza values (b, yazi) on conflict (uye) do update set metin = excluded.metin; end $$;
create or replace function public.yonetim_imza_sil(kim uuid) returns void language plpgsql security definer set search_path = '' as $$
begin perform public.yonetici_sart(); delete from public.imza where uye = kim; end $$;

-- Forum bildirimleri. tur: alinti, bahis, yanit (takip ettiğin konuya), konu (takip ettiğin bölüme), cozum, tepki
create or replace function public.forum_zil() returns json language sql stable security definer set search_path = '' as $$
  with b as (select auth.uid() as id, coalesce((select t from public.forum_bakis where uye = auth.uid()), '-infinity') as bk),
  y as (select y.id, k.id as konu, k.baslik, y.uye, y.metin, y.t, case when a.uye = b.id then 'alinti' when exists (select 1 from public.gonderi_bahis h where h.gonderi = y.id and h.uye = b.id) then 'bahis' when y.ust is null then 'konu' else 'yanit' end as tur, null::int as tepki, y.ust
    from b, public.gonderi y join public.gonderi k on k.id = coalesce(y.ust, y.id) left join public.gonderi a on a.id = y.alinti
    where b.id is not null and y.uye <> b.id and y.t > now() - interval '90 days' and (a.uye = b.id or exists (select 1 from public.gonderi_bahis h where h.gonderi = y.id and h.uye = b.id)
      or y.ust is not null and exists (select 1 from public.konu_izle i where i.konu = y.ust and i.uye = b.id and i.acik and y.t >= i.t)
      or y.ust is null and exists (select 1 from public.bolum_izle i where i.bolum = y.bolum and i.uye = b.id and y.t >= i.t))
      and public.gonderi_gorunur(y.id) and public.gonderi_gorunur(k.id) order by y.id desc limit 40),
  t as (select g.id, k.id as konu, k.baslik, x.uye, g.metin, x.t, 'tepki' as tur, x.tur::int as tepki, g.ust from b, public.gonderi_begeni x join public.gonderi g on g.id = x.gonderi join public.gonderi k on k.id = coalesce(g.ust, g.id)
    where g.uye = b.id and x.uye <> b.id and x.t > now() - interval '90 days' and not public.yasakli(x.uye) and not exists (select 1 from public.engel e where e.uye = b.id and e.kimi = x.uye) and public.gonderi_gorunur(k.id) order by x.t desc limit 40),
  c as (select g.id, k.id as konu, k.baslik, k.uye, g.metin, k.cozum_t as t, 'cozum' as tur, null::int as tepki, g.ust from b, public.gonderi g join public.gonderi k on k.id = g.ust and k.cozum = g.id
    where g.uye = b.id and k.uye <> b.id and k.cozum_t > now() - interval '90 days' and public.gonderi_gorunur(g.id) and public.gonderi_gorunur(k.id) order by k.cozum_t desc limit 20)
  select coalesce(json_agg(json_build_object('id', q.id, 'konu', q.konu, 'baslik', q.baslik, 'uye', q.uye, 'ad', u.ad, 'ozet', left(q.metin, 160), 'tur', q.tur, 'tepki', q.tepki, 'alintiladi', q.tur = 'alinti', 't', q.t, 'yeni', q.t > b.bk,
    'sira', case when q.ust is not null then (select count(*) from public.gonderi z where z.ust = q.ust and z.id < q.id and public.gonderi_gorunur(z.id)) end) order by q.t desc), '[]')
  from (select * from (select * from y union all select * from t union all select * from c) h order by h.t desc limit 50) q join public.uyeler u on u.id = q.uye, b $$;

-- İzinler: okumak serbest, yazmak giriş ister
do $$ declare f regprocedure; begin
  for f in select p.oid::regprocedure from pg_proc p where p.pronamespace = 'public'::regnamespace and p.proname in ('forum_hepsi_okundu','gonderi_tepki','konu_takip','bolum_takip','gonderi_kaydet','kaydettiklerim','konu_etiketle','cozum_sec','imzam','imza_koy','yonetim_imza_sil','forum_zil') loop
    execute format('revoke all on function %s from public, anon', f); execute format('grant execute on function %s to authenticated', f); end loop;
  for f in select p.oid::regprocedure from pg_proc p where p.pronamespace = 'public'::regnamespace and p.proname in ('forum_konular','forum_bolumler','konu_oku','yazi_yeri','konu_bak','tepkiler') loop
    execute format('revoke all on function %s from public', f); execute format('grant execute on function %s to anon, authenticated', f); end loop;
  for f in select p.oid::regprocedure from pg_proc p where p.pronamespace = 'public'::regnamespace and p.proname in ('gonderi_ardi','forum_taban','tepki_ozet','gonderi_json') loop
    execute format('revoke all on function %s from public, anon, authenticated', f); end loop; end $$;
notify pgrst, 'reload schema';

-- Denetim: iki sayı da 0 olmalı
select (select count(*) from pg_class where relnamespace = 'public'::regnamespace and relkind = 'r' and not relrowsecurity) as korumasiz_tablo,
  (select count(*) from pg_proc where pronamespace = 'public'::regnamespace and prosecdef and proconfig is null) as acik_islev;
