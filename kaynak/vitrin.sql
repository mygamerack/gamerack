-- Gamerack: profil vitrini, oyun ipuçları ve bulmaca ligi. kulup.sql'den sonra, Supabase SQL Editor'e bütünüyle yapıştırılıp çalıştırılır. Yeniden çalıştırmak zarar vermez; var olan kayıtlar kalır.
-- Tablolara doğrudan erişim yoktur; her iş aşağıdaki denetimli işlevlerden geçer.

-- ---- Vitrin: üyenin sayfasının üstünde duran en çok 5 oyun ve zemin rengi. Kütüphanesi gizli olsa da herkes görür (üyeye yazılır)
create table if not exists public.vitrin (uye uuid primary key references public.uyeler on delete cascade, oyunlar text[] not null default '{}' check (cardinality(oyunlar) <= 5), zemin smallint not null default 0 check (zemin between 0 and 8));
-- ---- Oyun ipuçları
create table if not exists public.ipucu (id bigint generated always as identity primary key, uye uuid not null references public.uyeler on delete cascade, oyun text not null check (oyun ~ '^[a-z0-9-]{1,64}$'),
  oyun_ad text not null check (length(oyun_ad) between 1 and 160), yazi text not null check (length(yazi) between 3 and 400), onayli boolean not null default false, t timestamptz not null default now());
create index if not exists ipucu_oyun on public.ipucu (oyun, t desc);
create index if not exists ipucu_uye on public.ipucu (uye, t desc);
create table if not exists public.ipucu_oy (ipucu bigint not null references public.ipucu on delete cascade, uye uuid not null references public.uyeler on delete cascade, t timestamptz not null default now(), primary key (ipucu, uye));
create index if not exists ipucu_oy_uye on public.ipucu_oy (uye, t desc);
create table if not exists public.ipucu_sikayet (ipucu bigint not null references public.ipucu on delete cascade, uye uuid not null references public.uyeler on delete cascade, neden text not null default '' check (length(neden) <= 300), t timestamptz not null default now(), primary key (ipucu, uye));
create index if not exists ipucu_sikayet_uye on public.ipucu_sikayet (uye, t desc);
-- ---- Bulmaca ligi. gun: 1970'ten beri geçen gün (Türkiye saati), tahmin: kaçıncı tahminde bildi, 0 bilemedi
create table if not exists public.bulmaca_skor (gun int not null, uye uuid not null references public.uyeler on delete cascade, tahmin smallint not null check (tahmin between 0 and 8), t timestamptz not null default now(), primary key (gun, uye));
create index if not exists bulmaca_skor_uye on public.bulmaca_skor (uye);
do $$ declare x text; begin
  foreach x in array array['vitrin','ipucu','ipucu_oy','ipucu_sikayet','bulmaca_skor'] loop
    execute format('alter table public.%I enable row level security', x);
    execute format('revoke all on public.%I from anon, authenticated', x);
  end loop; end $$;

-- ---- Bulmaca ligi işlevleri. İlk tahminde bilen 10, sekizincide bilen 3, bilemeyen 1 puan alır. Hafta pazartesi başlar
create or replace function public.bulmaca_gunu() returns int language sql stable set search_path = '' as $$ select (now() at time zone 'Europe/Istanbul')::date - date '1970-01-01' $$;
create or replace function public.bulmaca_haftasi(g int) returns int language sql immutable set search_path = '' as $$ select g - (g + 3) % 7 $$;
create or replace function public.bulmaca_sirala(bas int) returns table (sira bigint, uye uuid, puan bigint, oyun bigint, bildi bigint) language sql stable security definer set search_path = '' as $$
  select row_number() over (order by sum(case when s.tahmin = 0 then 1 else 11 - s.tahmin end) desc, count(*) filter (where s.tahmin > 0) desc, max(s.t), s.uye), s.uye,
    sum(case when s.tahmin = 0 then 1 else 11 - s.tahmin end), count(*), count(*) filter (where s.tahmin > 0)
  from public.bulmaca_skor s where s.gun between bas and bas + 6 and not public.yasakli(s.uye) group by s.uye $$;
-- Haftanın birincisi: o hafta en az 3 üye oynadıysa ve hafta bittiyse
create or replace function public.bulmaca_kupa(kim uuid) returns int language sql stable security definer set search_path = '' as $$
  select count(*)::int from (select distinct public.bulmaca_haftasi(s.gun) as h from public.bulmaca_skor s where s.uye = kim) w
    where w.h < public.bulmaca_haftasi(public.bulmaca_gunu()) and (select count(distinct x.uye) from public.bulmaca_skor x where x.gun between w.h and w.h + 6) >= 3
      and (select r.uye from public.bulmaca_sirala(w.h) r where r.sira = 1) = kim $$;
create or replace function public.bulmaca_gir(hangi int, kacta int) returns void language plpgsql security definer set search_path = '' as $$
declare b uuid := public.uye_sart(); begin
  if hangi is distinct from public.bulmaca_gunu() or coalesce(kacta, -1) not between 0 and 8 then raise exception 'gecersiz'; end if;
  insert into public.bulmaca_skor (gun, uye, tahmin) values (hangi, b, kacta) on conflict do nothing; end $$;
create or replace function public.bulmaca_lig(gecen boolean default false) returns jsonb language sql stable security definer set search_path = '' as $$
  with h as (select public.bulmaca_haftasi(public.bulmaca_gunu()) - case when gecen then 7 else 0 end as bas), b as (select case when public.iki_adim() then auth.uid() end as id),
    r as (select s.*, u.ad from public.bulmaca_sirala((select bas from h)) s join public.uyeler u on u.id = s.uye)
  select jsonb_build_object('bas', (select bas from h), 'kisi', (select count(*) from r),
    'l', (select coalesce(jsonb_agg(jsonb_build_object('sira', q.sira, 'id', q.uye, 'ad', q.ad, 'puan', q.puan, 'oyun', q.oyun, 'bildi', q.bildi) order by q.sira), '[]') from (select * from r where r.sira <= 30) q),
    'ben', (select jsonb_build_object('sira', r.sira, 'puan', r.puan, 'oyun', r.oyun, 'bildi', r.bildi) from r where r.uye = (select id from b)),
    'bugun', (select s.tahmin from public.bulmaca_skor s where s.uye = (select id from b) and s.gun = public.bulmaca_gunu()),
    'birinci', (select jsonb_build_object('id', u.id, 'ad', u.ad, 'puan', g.puan) from public.bulmaca_sirala((select bas - 7 from h)) g join public.uyeler u on u.id = g.uye where g.sira = 1
      and (select count(*) from public.bulmaca_sirala((select bas - 7 from h))) >= 3)) $$;

-- ---- Vitrin işlevleri
create or replace function public.uye_vitrin(kim uuid) returns jsonb language sql stable security definer set search_path = '' as $$
  select jsonb_build_object('oyunlar', coalesce(to_jsonb(v.oyunlar), '[]'), 'zemin', coalesce(v.zemin, 0), 'kupa', public.bulmaca_kupa(u.id))
  from public.uyeler u left join public.vitrin v on v.uye = u.id where u.id = kim and not public.yasakli(u.id)
    and not exists (select 1 from public.engel e where e.uye = u.id and e.kimi = auth.uid()) $$;
create or replace function public.vitrin_koy(liste text[], renk int) returns void language plpgsql security definer set search_path = '' as $$
declare b uuid := public.uye_sart(); begin
  if liste is null or cardinality(liste) > 5 or coalesce(renk, -1) not between 0 and 8 or exists (select 1 from unnest(liste) x where coalesce(x, '') !~ '^[a-z0-9-]{1,64}$')
    or (select count(distinct x) from unnest(liste) x) <> cardinality(liste) then raise exception 'gecersiz'; end if;
  insert into public.vitrin values (b, liste, renk) on conflict (uye) do update set oyunlar = excluded.oyunlar, zemin = excluded.zemin; end $$;

-- ---- İpucu işlevleri. Yazanı yasaklı değilse, aranızda engel yoksa ve üç üye bildirmediyse (ya da yönetici baktıysa) görünür
create or replace function public.ipucu_gorunur(no bigint) returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.ipucu i where i.id = no and not public.yasakli(i.uye)
    and not exists (select 1 from public.engel e where (e.uye = auth.uid() and e.kimi = i.uye) or (e.uye = i.uye and e.kimi = auth.uid()))
    and (i.onayli or i.uye = auth.uid() or (select count(*) from public.ipucu_sikayet s where s.ipucu = i.id) < 3 or public.yonetici_mi())) $$;
create or replace function public.ipuclari(hangi text) returns table (id bigint, uye uuid, ad text, yazi text, fayda bigint, benden boolean, t timestamptz) language sql stable security definer set search_path = '' as $$
  select i.id, i.uye, u.ad, i.yazi, (select count(*) from public.ipucu_oy o where o.ipucu = i.id and not public.yasakli(o.uye)) as f, exists (select 1 from public.ipucu_oy o where o.ipucu = i.id and o.uye = auth.uid()), i.t
  from public.ipucu i join public.uyeler u on u.id = i.uye where i.oyun = hangi and public.ipucu_gorunur(i.id) order by f desc, i.t desc limit 100 $$;
create or replace function public.ipucu_yaz(no bigint, hangi text, hangi_ad text, metin text) returns bigint language plpgsql security definer set search_path = '' as $$
declare b uuid := public.uye_sart(); n bigint; begin
  metin := regexp_replace(btrim(coalesce(metin, ''), E' \n\r\t'), E'\n{3,}', E'\n\n', 'g'); hangi_ad := btrim(regexp_replace(coalesce(hangi_ad, ''), '\s+', ' ', 'g'));
  if coalesce(hangi, '') !~ '^[a-z0-9-]{1,64}$' or length(hangi_ad) not between 1 and 160 or length(metin) not between 3 and 400 then raise exception 'gecersiz'; end if;
  perform pg_advisory_xact_lock(hashtextextended(b::text, 14));
  if no is not null then
    -- Onay düşer: onaylı bir yazı sonradan değiştirilip denetimden kaçamaz
    update public.ipucu i set yazi = metin, onayli = false where i.id = no and i.uye = b returning i.id into n;
    if n is null then raise exception 'ipucu_yok'; end if; return n;
  end if;
  if (select count(*) from public.ipucu i where i.uye = b and i.oyun = hangi) >= 5 then raise exception 'ipucu_dolu'; end if;
  if (select count(*) from public.ipucu i where i.uye = b and i.t > now() - interval '1 hour') >= 10 or (select count(*) from public.ipucu i where i.uye = b and i.t > now() - interval '1 day') >= 30 then raise exception 'cok_hizli'; end if;
  insert into public.ipucu (uye, oyun, oyun_ad, yazi) values (b, hangi, hangi_ad, metin) returning id into n; return n; end $$;
create or replace function public.ipucu_sil(no bigint) returns void language plpgsql security definer set search_path = '' as $$
declare b uuid := auth.uid(); begin
  if b is null or not public.iki_adim() then raise exception 'giris_gerek' using errcode = '42501'; end if;
  delete from public.ipucu where id = no and (uye = b or public.yonetici_mi()); end $$;
create or replace function public.ipucu_faydali(no bigint, durum boolean) returns void language plpgsql security definer set search_path = '' as $$
declare b uuid := public.uye_sart(); begin
  if durum is null then raise exception 'gecersiz'; end if;
  if not durum then delete from public.ipucu_oy where ipucu = no and uye = b; return; end if;
  if not exists (select 1 from public.ipucu i where i.id = no and i.uye <> b) or not public.ipucu_gorunur(no) then raise exception 'ipucu_yok'; end if;
  if (select count(*) from public.ipucu_oy where uye = b and t > now() - interval '1 hour') >= 120 then raise exception 'cok_hizli'; end if;
  insert into public.ipucu_oy (ipucu, uye) values (no, b) on conflict do nothing; end $$;
create or replace function public.ipucu_bildir(hangi bigint, yazi text default '') returns void language plpgsql security definer set search_path = '' as $$
declare b uuid := public.uye_sart(); begin
  if (select count(*) from public.ipucu_sikayet where uye = b and t > now() - interval '1 day') >= 20 then raise exception 'cok_hizli'; end if;
  if not exists (select 1 from public.ipucu i where i.id = hangi and i.uye <> b) or not public.ipucu_gorunur(hangi) then raise exception 'ipucu_yok'; end if;
  insert into public.ipucu_sikayet (ipucu, uye, neden) values (hangi, b, left(btrim(coalesce(yazi, '')), 300)) on conflict do nothing; end $$;
create or replace function public.yonetim_ipucu() returns table (id bigint, ad text, oyun_ad text, yazi text, sayi bigint, nedenler text[]) language plpgsql stable security definer set search_path = '' as $$
#variable_conflict use_column
begin perform public.yonetici_sart();
  return query select i.id, u.ad, i.oyun_ad, i.yazi, count(*), array_agg(s.neden) filter (where s.neden <> '') from public.ipucu_sikayet s join public.ipucu i on i.id = s.ipucu join public.uyeler u on u.id = i.uye
    where not i.onayli group by i.id, u.ad order by count(*) desc, i.id desc limit 50; end $$;
create or replace function public.yonetim_ipucu_onayla(hangi bigint) returns void language plpgsql security definer set search_path = '' as $$
begin perform public.yonetici_sart(); update public.ipucu set onayli = true where id = hangi; delete from public.ipucu_sikayet where ipucu = hangi; end $$;

-- İzinler: lig, vitrin ve ipuçlarını okumak serbest, gerisi giriş ister
do $$ declare f regprocedure; begin
  for f in select p.oid::regprocedure from pg_proc p where p.pronamespace = 'public'::regnamespace and p.proname in ('bulmaca_gir','vitrin_koy','ipucu_yaz','ipucu_sil','ipucu_faydali','ipucu_bildir','yonetim_ipucu','yonetim_ipucu_onayla') loop
    execute format('revoke all on function %s from public, anon', f); execute format('grant execute on function %s to authenticated', f); end loop;
  for f in select p.oid::regprocedure from pg_proc p where p.pronamespace = 'public'::regnamespace and p.proname in ('bulmaca_lig','uye_vitrin','ipuclari') loop
    execute format('revoke all on function %s from public', f); execute format('grant execute on function %s to anon, authenticated', f); end loop;
  for f in select p.oid::regprocedure from pg_proc p where p.pronamespace = 'public'::regnamespace and p.proname in ('bulmaca_gunu','bulmaca_haftasi','bulmaca_sirala','bulmaca_kupa','ipucu_gorunur') loop
    execute format('revoke all on function %s from public, anon, authenticated', f); end loop; end $$;
notify pgrst, 'reload schema';

-- Denetim: iki sayı da 0 olmalı
select (select count(*) from pg_class where relnamespace = 'public'::regnamespace and relkind = 'r' and not relrowsecurity) as korumasiz_tablo,
  (select count(*) from pg_proc where pronamespace = 'public'::regnamespace and prosecdef and proconfig is null) as acik_islev;
