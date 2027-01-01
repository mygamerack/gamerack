-- Gamerack: ayın oyunu kulübü, oyun günlüğü, oyun sırası ve harcama kaydı. arkadas.sql ve ekler.sql'den sonra, Supabase SQL Editor'e bütünüyle yapıştırılıp çalıştırılır. Yeniden çalıştırmak zarar vermez; var olan kayıtlar kalır.
-- Tablolara doğrudan erişim yoktur; her iş aşağıdaki denetimli işlevlerden geçer.

-- ---- Ayın oyunu kulübü. ay: 202702 gibi. Üyeler gelecek ayın oyununu oylar; ay başlayınca en çok oy alan kendiliğinden ayın oyunu olur (Türkiye saati)
create table if not exists public.kulup_oy (ay int not null check (ay between 202601 and 210012), uye uuid not null references public.uyeler on delete cascade,
  oyun text not null check (oyun ~ '^[a-z0-9-]{1,64}$'), t timestamptz not null default now(), primary key (ay, uye));
create index if not exists kulup_oy_uye on public.kulup_oy (uye);
create table if not exists public.kulup_ay (ay int primary key check (ay between 202601 and 210012), oyun text not null check (oyun ~ '^[a-z0-9-]{1,64}$'), elle boolean not null default false);
create table if not exists public.kulup_uye (ay int not null references public.kulup_ay on delete cascade, uye uuid not null references public.uyeler on delete cascade,
  bitti boolean not null default false, t timestamptz not null default now(), primary key (ay, uye));
create index if not exists kulup_uye_uye on public.kulup_uye (uye);

-- ---- Oyun günlüğü. Yalnız yazan görür; paylas açıksa arkadaş akışında da çıkar. ad: arşivde bulunmayan oyunun adı
create table if not exists public.gunluk (id bigint generated always as identity primary key, uye uuid not null references public.uyeler on delete cascade,
  gun date not null, oyun text not null check (oyun ~ '^[a-z0-9-]{1,64}$'), ad text not null check (length(ad) between 1 and 160), dk int not null default 0 check (dk between 0 and 1440),
  yazi text not null default '' check (length(yazi) <= 500), paylas boolean not null default false, onayli boolean not null default false, t timestamptz not null default now());
create index if not exists gunluk_uye on public.gunluk (uye, gun desc);
create index if not exists gunluk_t on public.gunluk (t desc) where paylas;
create table if not exists public.gunluk_sikayet (gunluk bigint not null references public.gunluk on delete cascade, uye uuid not null references public.uyeler on delete cascade,
  neden text not null default '' check (length(neden) <= 300), t timestamptz not null default now(), primary key (gunluk, uye));
create index if not exists gunluk_sikayet_uye on public.gunluk_sikayet (uye, t desc);

-- ---- Oyun sırası ve harcama: yalnız üyenin kendisi okur
create table if not exists public.oyun_sira (uye uuid primary key references public.uyeler on delete cascade, l jsonb not null default '[]' check (jsonb_typeof(l) = 'array' and jsonb_array_length(l) <= 200 and octet_length(l::text) < 20000));
create table if not exists public.harcama (uye uuid not null references public.uyeler on delete cascade, oyun text not null check (oyun ~ '^[a-z0-9-]{1,64}$'),
  tutar numeric(9,2) not null check (tutar >= 0), birim text not null check (birim in ('TRY','USD','EUR')), primary key (uye, oyun));
do $$ declare x text; begin
  foreach x in array array['kulup_oy','kulup_ay','kulup_uye','gunluk','gunluk_sikayet','oyun_sira','harcama'] loop
    execute format('alter table public.%I enable row level security', x);
    execute format('revoke all on public.%I from anon, authenticated', x);
  end loop; end $$;

-- ---- Kulüp işlevleri
create or replace function public.kulup_ayi(ek int default 0) returns int language sql stable set search_path = '' as
$$ select to_char((now() at time zone 'Europe/Istanbul') + make_interval(months => ek), 'YYYYMM')::int $$;
-- Ay başladıktan sonraki ilk bakışta kazanan yazılır ve değişmez. Eşitlikte o oya önce ulaşan kazanır. Hiç oy yoksa ay boş kalır
create or replace function public.kulup_kur() returns void language plpgsql security definer set search_path = '' as $$
declare a int := public.kulup_ayi(); begin
  if not exists (select 1 from public.kulup_ay where ay = a) then
    insert into public.kulup_ay (ay, oyun) select a, o.oyun from public.kulup_oy o where o.ay = a and not public.yasakli(o.uye) group by o.oyun order by count(*) desc, max(o.t), o.oyun limit 1 on conflict do nothing;
  end if; end $$;
create or replace function public.kulup() returns jsonb language plpgsql volatile security definer set search_path = '' as $$
declare a int := public.kulup_ayi(); g int := public.kulup_ayi(1); b uuid := case when public.iki_adim() then auth.uid() end; begin
  perform public.kulup_kur();
  return (with u as (select k.ay, k.uye, k.bitti, k.t, y.ad from public.kulup_uye k join public.uyeler y on y.id = k.uye where not public.yasakli(k.uye)),
    o as (select x.oyun, count(*) as n, max(x.t) as t from public.kulup_oy x where x.ay = g and not public.yasakli(x.uye) group by x.oyun)
    select jsonb_build_object('ay', a, 'oyun', (select k.oyun from public.kulup_ay k where k.ay = a),
      'oynayan', (select count(*) from u where u.ay = a), 'biten', (select count(*) from u where u.ay = a and u.bitti), 'ben', (select u.bitti from u where u.ay = a and u.uye = b),
      'uyeler', (select coalesce(jsonb_agg(jsonb_build_object('id', q.uye, 'ad', q.ad, 'bitti', q.bitti) order by q.bitti desc, q.t), '[]') from (select * from u where u.ay = a
        and not exists (select 1 from public.engel e where (e.uye = b and e.kimi = u.uye) or (e.uye = u.uye and e.kimi = b)) order by u.bitti desc, u.t limit 60) q),
      'gelecek', g, 'oyum', (select x.oyun from public.kulup_oy x where x.ay = g and x.uye = b), 'toplam', (select coalesce(sum(o.n), 0) from o),
      'adaylar', (select coalesce(jsonb_agg(jsonb_build_object('oyun', q.oyun, 'n', q.n) order by q.n desc, q.t, q.oyun), '[]') from (select * from o order by o.n desc, o.t, o.oyun limit 8) q),
      'eski', (select coalesce(jsonb_agg(jsonb_build_object('ay', k.ay, 'oyun', k.oyun, 'oynayan', (select count(*) from u where u.ay = k.ay), 'biten', (select count(*) from u where u.ay = k.ay and u.bitti)) order by k.ay desc), '[]')
        from (select * from public.kulup_ay where ay < a order by ay desc limit 24) k))); end $$;
create or replace function public.kulup_oyla(hangi text default null) returns void language plpgsql security definer set search_path = '' as $$
declare b uuid := public.uye_sart(); g int := public.kulup_ayi(1); begin
  if coalesce(hangi, 'x') !~ '^[a-z0-9-]{1,64}$' then raise exception 'gecersiz'; end if;
  if hangi is null then delete from public.kulup_oy where ay = g and uye = b;
  else insert into public.kulup_oy (ay, uye, oyun) values (g, b, hangi) on conflict (ay, uye) do update set oyun = excluded.oyun, t = now() where public.kulup_oy.oyun <> excluded.oyun; end if; end $$;
-- bitirdim boşsa üye bu ayın kulübünden ayrılır
create or replace function public.kulup_katil(bitirdim boolean default null) returns void language plpgsql security definer set search_path = '' as $$
declare b uuid := public.uye_sart(); a int := public.kulup_ayi(); begin
  perform public.kulup_kur();
  if not exists (select 1 from public.kulup_ay where ay = a) then raise exception 'kulup_bos'; end if;
  if bitirdim is null then delete from public.kulup_uye where ay = a and uye = b;
  else insert into public.kulup_uye (ay, uye, bitti) values (a, b, bitirdim) on conflict (ay, uye) do update set bitti = excluded.bitti, t = now(); end if; end $$;
-- Yönetici bu ayın oyununu elle seçebilir ya da değiştirebilir; oyun değişirse katılanlar sıfırlanır
create or replace function public.yonetim_kulup(hangi text) returns void language plpgsql security definer set search_path = '' as $$
declare a int := public.kulup_ayi(); begin perform public.yonetici_sart();
  if coalesce(hangi, '') !~ '^[a-z0-9-]{1,64}$' then raise exception 'gecersiz'; end if;
  delete from public.kulup_ay where ay = a and oyun <> hangi;
  insert into public.kulup_ay values (a, hangi, true) on conflict do nothing; end $$;

-- ---- Günlük işlevleri
create or replace function public.gunluk_yaz(no bigint, hangi_gun date, hangi text, hangi_ad text, sure int, metin text, acik boolean) returns bigint language plpgsql security definer set search_path = '' as $$
declare b uuid := public.uye_sart(); n bigint; begin
  metin := regexp_replace(btrim(coalesce(metin, ''), E' \n\r\t'), E'\n{3,}', E'\n\n', 'g'); hangi_ad := btrim(regexp_replace(coalesce(hangi_ad, ''), '\s+', ' ', 'g'));
  if hangi_gun is null or hangi_gun > (now() at time zone 'Pacific/Kiritimati')::date or hangi_gun < date '1990-01-01' or coalesce(hangi, '') !~ '^[a-z0-9-]{1,64}$' or length(hangi_ad) not between 1 and 160
    or coalesce(sure, -1) not between 0 and 1440 or length(metin) > 500 or acik is null then raise exception 'gecersiz'; end if;
  perform pg_advisory_xact_lock(hashtextextended(b::text, 12));
  if acik and (select count(*) from public.gunluk g where g.uye = b and g.paylas and g.t > now() - interval '1 day' and g.id is distinct from no) >= 10 then raise exception 'gunluk_paylas_cok'; end if;
  if no is not null then
    -- Onay düşer: onaylı bir yazı sonradan değiştirilip denetimden kaçamaz. Yeni paylaşılan kayıt akışın başına gelir
    update public.gunluk g set gun = hangi_gun, oyun = hangi, ad = hangi_ad, dk = sure, yazi = metin, onayli = false, t = case when acik and not g.paylas then now() else g.t end, paylas = acik where g.id = no and g.uye = b returning g.id into n;
    if n is null then raise exception 'gunluk_yok'; end if; return n;
  end if;
  if (select count(*) from public.gunluk g where g.uye = b and g.gun = hangi_gun) >= 20 or (select count(*) from public.gunluk g where g.uye = b) >= 10000
    or (select count(*) from public.gunluk g where g.uye = b and g.t > now() - interval '1 hour') >= 60 then raise exception 'cok_hizli'; end if;
  insert into public.gunluk (uye, gun, oyun, ad, dk, yazi, paylas) values (b, hangi_gun, hangi, hangi_ad, sure, metin, acik) returning id into n; return n; end $$;
create or replace function public.gunluk_sil(no bigint) returns void language plpgsql security definer set search_path = '' as $$
declare b uuid := auth.uid(); begin
  if b is null or not public.iki_adim() then raise exception 'giris_gerek' using errcode = '42501'; end if;
  delete from public.gunluk where id = no and (uye = b or (paylas and public.yonetici_mi())); end $$;
create or replace function public.gunlugum(bas date, son date) returns table (id bigint, gun date, oyun text, ad text, dk int, yazi text, paylas boolean) language sql stable security definer set search_path = '' as $$
  select g.id, g.gun, g.oyun, g.ad, g.dk, g.yazi, g.paylas from public.gunluk g where g.uye = auth.uid() and (select public.iki_adim()) and g.gun between bas and least(son, bas + 62) order by g.gun desc, g.id desc $$;
-- Paylaşılan kayıt: yazanı yasaklı değilse, aranızda engel yoksa ve üç üye bildirmediyse (ya da yönetici baktıysa) görünür
create or replace function public.gunluk_gorunur(no bigint) returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.gunluk g where g.id = no and g.paylas and not public.yasakli(g.uye)
    and not exists (select 1 from public.engel e where (e.uye = auth.uid() and e.kimi = g.uye) or (e.uye = g.uye and e.kimi = auth.uid()))
    and (g.onayli or g.uye = auth.uid() or (select count(*) from public.gunluk_sikayet s where s.gunluk = g.id) < 3 or public.yonetici_mi())) $$;
create or replace function public.gunluk_bildir(hangi bigint, yazi text default '') returns void language plpgsql security definer set search_path = '' as $$
declare b uuid := public.uye_sart(); begin
  if (select count(*) from public.gunluk_sikayet where uye = b and t > now() - interval '1 day') >= 20 then raise exception 'cok_hizli'; end if;
  if not exists (select 1 from public.gunluk g where g.id = hangi and g.uye <> b) or not public.gunluk_gorunur(hangi) then raise exception 'gunluk_yok'; end if;
  insert into public.gunluk_sikayet (gunluk, uye, neden) values (hangi, b, left(btrim(coalesce(yazi, '')), 300)) on conflict do nothing; end $$;
create or replace function public.yonetim_gunluk() returns table (id bigint, ad text, oyun_ad text, yazi text, sayi bigint, nedenler text[]) language plpgsql stable security definer set search_path = '' as $$
#variable_conflict use_column
begin perform public.yonetici_sart();
  return query select g.id, u.ad, g.ad, g.yazi, count(*), array_agg(s.neden) filter (where s.neden <> '') from public.gunluk_sikayet s join public.gunluk g on g.id = s.gunluk join public.uyeler u on u.id = g.uye
    where g.paylas and not g.onayli group by g.id, u.ad order by count(*) desc, g.id desc limit 50; end $$;
create or replace function public.yonetim_gunluk_onayla(hangi bigint) returns void language plpgsql security definer set search_path = '' as $$
begin perform public.yonetici_sart(); update public.gunluk set onayli = true where id = hangi; delete from public.gunluk_sikayet where gunluk = hangi; end $$;

-- ---- Sıra ve harcama işlevleri
create or replace function public.ozelim() returns jsonb language sql stable security definer set search_path = '' as $$
  select jsonb_build_object('sira', (select s.l from public.oyun_sira s where s.uye = auth.uid()),
    'harcama', (select coalesce(jsonb_object_agg(h.oyun, jsonb_build_array(h.tutar, h.birim)), '{}') from public.harcama h where h.uye = auth.uid())) where auth.uid() is not null and public.iki_adim() $$;
create or replace function public.sira_koy(liste text[]) returns void language plpgsql security definer set search_path = '' as $$
declare b uuid := public.uye_sart(); begin
  if liste is null or cardinality(liste) > 200 or exists (select 1 from unnest(liste) x where coalesce(x, '') !~ '^[a-z0-9-]{1,64}$') then raise exception 'gecersiz'; end if;
  insert into public.oyun_sira values (b, to_jsonb(liste)) on conflict (uye) do update set l = excluded.l; end $$;
-- kayit: {"oyun": [tutar, "TRY"], "oyun2": null}; null silinir
create or replace function public.harcama_koy(kayit jsonb) returns void language plpgsql security definer set search_path = '' as $$
declare b uuid := public.uye_sart(); begin
  if jsonb_typeof(kayit) is distinct from 'object' or octet_length(kayit::text) > 100000 then raise exception 'gecersiz'; end if;
  perform pg_advisory_xact_lock(hashtextextended(b::text, 13));
  delete from public.harcama h using jsonb_each(kayit) x where h.uye = b and h.oyun = x.key and jsonb_typeof(x.value) = 'null';
  insert into public.harcama (uye, oyun, tutar, birim) select b, x.key, (x.value ->> 0)::numeric, x.value ->> 1 from jsonb_each(kayit) x where jsonb_typeof(x.value) <> 'null'
    on conflict (uye, oyun) do update set tutar = excluded.tutar, birim = excluded.birim;
  if (select count(*) from public.harcama h where h.uye = b) > 5000 then raise exception 'sinir'; end if; end $$;

-- ---- Arkadaş akışı: arkadas.sql'deki işlevin aynısı, paylaşılan günlük kayıtları eklenmiş hâli
create or replace function public.arkadas_akis(hepsi boolean default true, once timestamptz default null, sonno text default null)
returns table (no text, tur text, uye uuid, ad text, t timestamptz, oyun text, oyun_ad text, puan int, adet int, baslik text, metin text)
language sql stable security definer set search_path = '' as $$
  with kisi as materialized (select u.id, u.ad, u.acik from public.uyeler u
      where (hepsi or exists (select 1 from public.izle i where i.uye = auth.uid() and i.kimi = u.id)) and public.akis_gorunur(u.id)),
  a as (
    (select 'h' || h.id as no, h.tur, h.uye, h.t, h.oyun, left(k.v ->> 'n', 160) as oyun_ad,
        case when h.tur = 'bitti' and k.v ->> 's' ~ '^([1-9]|10)$' then (k.v ->> 's')::int end as puan, h.n as adet, null::text as baslik, null::text as metin
      from public.hareket h join kisi u on u.id = h.uye and u.acik left join public.kutuphane k on k.uye = h.uye and k.oyun = h.oyun
      where once is null or (h.t, 'h' || h.id) < (once, coalesce(sonno, '')) order by h.t desc, 'h' || h.id desc limit 30)
    union all
    (select * from (select 'y' || md5(y.uye::text || y.oyun) as no, 'yorum', y.uye, to_timestamp(y.t / 1000.0) as t, y.oyun, null::text, nullif(y.s, 0)::int, null::int, null::text, left(y.c, 200)
      from public.yorum y join kisi u on u.id = y.uye where btrim(y.c) <> '' and y.t > 0) q
      where once is null or (q.t, q.no) < (once, coalesce(sonno, '')) order by q.t desc, q.no desc limit 30)
    union all
    (select 'k' || g.id, 'konu', g.uye, g.t, null, g.oyun_ad, null, null, g.baslik, left(g.metin, 200)
      from public.gonderi g join kisi u on u.id = g.uye where g.ust is null and (once is null or (g.t, 'k' || g.id) < (once, coalesce(sonno, ''))) and public.gonderi_gorunur(g.id)
      order by g.t desc, 'k' || g.id desc limit 30)
    union all
    (select 'l' || l.id, 'liste', l.uye, l.t, l.oyunlar -> 0 ->> 0, null, null, jsonb_array_length(l.oyunlar), l.baslik, null
      from public.liste l join kisi u on u.id = l.uye where (once is null or (l.t, 'l' || l.id) < (once, coalesce(sonno, ''))) and public.liste_gorunur(l.id)
      order by l.t desc, 'l' || l.id desc limit 30)
    union all
    (select 'g' || g.id, 'gunluk', g.uye, g.t, g.oyun, g.ad, null, g.dk, null, g.yazi
      from public.gunluk g join kisi u on u.id = g.uye where g.paylas and (once is null or (g.t, 'g' || g.id) < (once, coalesce(sonno, ''))) and public.gunluk_gorunur(g.id)
      order by g.t desc, 'g' || g.id desc limit 30))
  select a.no, a.tur, a.uye, u.ad, a.t, a.oyun, a.oyun_ad, a.puan, a.adet, a.baslik, a.metin from a join kisi u on u.id = a.uye order by a.t desc, a.no desc limit 30 $$;

-- İzinler: kulübü okumak serbest, gerisi giriş ister
do $$ declare f regprocedure; begin
  for f in select p.oid::regprocedure from pg_proc p where p.pronamespace = 'public'::regnamespace and p.proname in ('kulup_oyla','kulup_katil','yonetim_kulup','gunluk_yaz','gunluk_sil','gunlugum','gunluk_bildir','yonetim_gunluk','yonetim_gunluk_onayla','ozelim','sira_koy','harcama_koy') loop
    execute format('revoke all on function %s from public, anon', f); execute format('grant execute on function %s to authenticated', f); end loop;
  for f in select p.oid::regprocedure from pg_proc p where p.pronamespace = 'public'::regnamespace and p.proname in ('kulup_ayi','kulup_kur','gunluk_gorunur') loop
    execute format('revoke all on function %s from public, anon, authenticated', f); end loop; end $$;
revoke all on function public.kulup() from public; grant execute on function public.kulup() to anon, authenticated;
revoke all on function public.arkadas_akis(boolean, timestamptz, text) from public; grant execute on function public.arkadas_akis(boolean, timestamptz, text) to anon, authenticated;
notify pgrst, 'reload schema';

-- Denetim: iki sayı da 0 olmalı
select (select count(*) from pg_class where relnamespace = 'public'::regnamespace and relkind = 'r' and not relrowsecurity) as korumasiz_tablo,
  (select count(*) from pg_proc where pronamespace = 'public'::regnamespace and prosecdef and proconfig is null) as acik_islev;
