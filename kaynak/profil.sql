-- Gamerack: üye kartı, yeni arka planlar ve site yönetimine özel hareketli resim. forum2.sql'den sonra, Supabase SQL Editor'e bütünüyle yapıştırılıp çalıştırılır. Yeniden çalıştırmak zarar vermez; var olan kayıtlar kalır.
-- Tabloya doğrudan erişim yoktur; her iş aşağıdaki denetimli işlevlerden geçer.

-- Hareketli profil resmi (gif) ve kendi arka planı (arka). Yalnız site yönetimi koyabilir
create table if not exists public.ozel_resim (uye uuid not null references public.uyeler on delete cascade, ne text not null check (ne in ('gif','arka')), veri text not null, t timestamptz not null default now(), primary key (uye, ne),
  constraint ozel_resim_veri check (length(veri) <= 1600000 and (veri like 'data:image/gif;base64,R0lGOD%' or ne = 'arka' and veri like 'data:image/jpeg;base64,/9j/%')));
alter table public.ozel_resim enable row level security;
revoke all on public.ozel_resim from anon, authenticated;

-- Hazır arka planlar herkese açık: 0 sade, 1-8 renkler, 9-14 desenler
alter table public.vitrin drop constraint if exists vitrin_zemin_check;
alter table public.vitrin add constraint vitrin_zemin_check check (zemin between 0 and 14);
create or replace function public.vitrin_koy(liste text[], renk int) returns void language plpgsql security definer set search_path = '' as $$
declare b uuid := public.uye_sart(); begin
  if liste is null or cardinality(liste) > 5 or coalesce(renk, -1) not between 0 and 14 or exists (select 1 from unnest(liste) x where coalesce(x, '') !~ '^[a-z0-9-]{1,64}$')
    or (select count(distinct x) from unnest(liste) x) <> cardinality(liste) then raise exception 'gecersiz'; end if;
  insert into public.vitrin values (b, liste, renk) on conflict (uye) do update set oyunlar = excluded.oyunlar, zemin = excluded.zemin; end $$;
create or replace function public.zemin_koy(renk int) returns void language plpgsql security definer set search_path = '' as $$
declare b uuid := public.uye_sart(); begin
  if coalesce(renk, -1) not between 0 and 14 then raise exception 'gecersiz'; end if;
  insert into public.vitrin (uye, zemin) values (b, renk) on conflict (uye) do update set zemin = excluded.zemin; end $$;

create or replace function public.ozel_koy(hangi text, icerik text) returns void language plpgsql security definer set search_path = '' as $$
declare b uuid := public.uye_sart(); begin
  if not public.yonetici_mi() then raise exception 'yetki_yok'; end if;
  if hangi is null or hangi not in ('gif','arka') then raise exception 'gecersiz'; end if;
  if icerik is null then delete from public.ozel_resim where uye = b and ne = hangi; return; end if;
  if length(icerik) > 1600000 or icerik !~ '^data:image/(gif|jpeg);base64,[A-Za-z0-9+/]+=*$' then raise exception 'gecersiz'; end if;
  insert into public.ozel_resim (uye, ne, veri) values (b, hangi, icerik) on conflict (uye, ne) do update set veri = excluded.veri, t = clock_timestamp(); end $$;
-- Resmin kendisi ayrı alınır ki listelerde her seferinde indirilmesin
create or replace function public.ozel_al(kim uuid, hangi text) returns text language sql stable security definer set search_path = '' as $$
  select o.veri from public.ozel_resim o join public.yonetici y on y.uye = o.uye where o.uye = kim and o.ne = hangi and not public.yasakli(kim) $$;
-- Adların yanındaki süsler: seçilen arka plan ile özel resimlerin sürümü. Süsü olmayan üye dönmez
create or replace function public.uye_sus(kimler uuid[]) returns table (id uuid, zemin smallint, gif bigint, arka bigint) language sql stable security definer set search_path = '' as $$
  select s.* from (select u.id, coalesce(v.zemin, 0::smallint) as zemin,
      (select (extract(epoch from o.t) * 1000)::bigint from public.ozel_resim o where o.uye = u.id and o.ne = 'gif' and y.uye is not null) as gif,
      (select (extract(epoch from o.t) * 1000)::bigint from public.ozel_resim o where o.uye = u.id and o.ne = 'arka' and y.uye is not null) as arka
    from public.uyeler u left join public.vitrin v on v.uye = u.id left join public.yonetici y on y.uye = u.id
    where u.id = any (kimler[1:60]) and not public.yasakli(u.id)
      and not exists (select 1 from public.engel e where e.uye = u.id and e.kimi = auth.uid())) s
  where s.zemin > 0 or s.gif is not null or s.arka is not null $$;

-- Üye kartı: çözüm sayısı eklendi, gerisi aynı. Kütüphanesi gizli üyenin oyun bilgisi verilmez
create or replace function public.uye_kart(kim text) returns json language sql stable security definer set search_path = '' as $$
  select json_build_object('id', u.id, 'ad', u.ad, 'olus', u.olus, 'acik', u.acik,
    'simdi', coalesce(v.t > now() - interval '5 minutes', false), 't', v.t,
    'konu', (select count(*) from public.gonderi g where g.uye = u.id and g.ust is null and public.gonderi_gorunur(g.id)),
    'yanit', (select count(*) from public.gonderi g where g.uye = u.id and g.ust is not null and public.gonderi_gorunur(g.id) and public.gonderi_gorunur(g.ust)),
    'begeni', (select count(*) from public.gonderi_begeni b join public.gonderi g on g.id = b.gonderi where g.uye = u.id and b.uye <> u.id and public.gonderi_gorunur(g.id)),
    'cozum', (select count(*) from public.gonderi g join public.gonderi k on k.id = g.ust and k.cozum = g.id where g.uye = u.id and public.gonderi_gorunur(g.id) and public.gonderi_gorunur(k.id)),
    'yaz', u.id is distinct from auth.uid() and (u.mesaj or public.yonetici_mi()) and not exists (select 1 from public.engel e where e.uye = u.id and e.kimi = auth.uid()),
    'kit', case when u.acik or u.id = auth.uid() then (select json_build_object('oyun', count(*),
        'saat', coalesce(round(sum(case when jsonb_typeof(k.v -> 'h') = 'number' then least((k.v ->> 'h')::numeric, 99999) else 0 end)), 0),
        'kapak', (select coalesce(json_agg(w.oyun), '[]') from (select z.oyun from public.kutuphane z where z.uye = u.id
          order by case when jsonb_typeof(z.v -> 's') = 'number' then (z.v ->> 's')::numeric else 0 end desc, case when jsonb_typeof(z.v -> 'h') = 'number' then (z.v ->> 'h')::numeric else 0 end desc, z.oyun limit 4) w))
      from public.kutuphane k where k.uye = u.id) end)
  from public.uyeler u left join public.varlik v on v.uye = u.id and public.varlik_gorunur(u.id)
  where u.ad = kim and (not public.yasakli(u.id) or public.yonetici_mi()) $$;

do $$ declare f regprocedure; begin
  for f in select p.oid::regprocedure from pg_proc p where p.pronamespace = 'public'::regnamespace and p.proname in ('vitrin_koy','zemin_koy','ozel_koy') loop
    execute format('revoke all on function %s from public, anon', f); execute format('grant execute on function %s to authenticated', f); end loop;
  for f in select p.oid::regprocedure from pg_proc p where p.pronamespace = 'public'::regnamespace and p.proname in ('ozel_al','uye_sus','uye_kart') loop
    execute format('revoke all on function %s from public', f); execute format('grant execute on function %s to anon, authenticated', f); end loop; end $$;
notify pgrst, 'reload schema';

-- Denetim: durum sütununda PROFIL KURULDU yazmalı, iki sayı da 0 olmalı
select case when to_regprocedure('public.uye_sus(uuid[])') is not null and to_regclass('public.ozel_resim') is not null then 'PROFIL KURULDU' else 'EKSIK' end as durum, (select count(*) from pg_class where relnamespace = 'public'::regnamespace and relkind = 'r' and not relrowsecurity) as korumasiz_tablo,
  (select count(*) from pg_proc where pronamespace = 'public'::regnamespace and prosecdef and proconfig is null) as acik_islev;
