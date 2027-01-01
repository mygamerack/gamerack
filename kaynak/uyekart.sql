-- Gamerack: çevrimiçi üyeler, aktif üyeler ve üye kartı. forum.sql'den sonra, Supabase SQL Editor'e bütünüyle yapıştırılıp çalıştırılır. Yeniden çalıştırmak zarar vermez.

-- Siteyi en son ne zaman kullandığı. "gizli" olanın zamanı hiç saklanmaz
create table if not exists public.varlik (uye uuid primary key references public.uyeler on delete cascade, t timestamptz, gizli boolean not null default false,
  constraint varlik_gizli check (not gizli or t is null));
create index if not exists varlik_t on public.varlik (t desc) where t is not null;
alter table public.varlik enable row level security;
revoke all on public.varlik from anon, authenticated;

-- Sayfa açıkken iki dakikada bir çağrılır; çevrimiçi görünüp görünmediğini döndürür
create or replace function public.burdayim() returns boolean language plpgsql security definer set search_path = '' as $$
declare b uuid := public.uye_sart(); begin
  insert into public.varlik as v (uye, t) values (b, now()) on conflict (uye) do update set t = now() where not v.gizli and (v.t is null or v.t < now() - interval '45 seconds');
  return (select not gizli from public.varlik where uye = b); end $$;
create or replace function public.gorunme_ayar(acik boolean) returns void language plpgsql security definer set search_path = '' as $$
declare b uuid := public.uye_sart(); begin
  if acik is null then raise exception 'gecersiz'; end if;
  insert into public.varlik (uye, t, gizli) values (b, case when acik then now() end, not acik) on conflict (uye) do update set t = excluded.t, gizli = excluded.gizli; end $$;
-- Çıkış yapınca çevrimiçi listesinden hemen düşer
create or replace function public.gidiyorum() returns void language sql security definer set search_path = '' as
$$ update public.varlik set t = now() - interval '5 minutes' where uye = auth.uid() and t > now() - interval '5 minutes' $$;

-- Bakan kişi bu üyenin görülme zamanını görebilir mi: yasaklı değil ve bakanı engellememiş
create or replace function public.varlik_gorunur(kim uuid) returns boolean language sql stable security definer set search_path = '' as $$
  select not public.yasakli(kim) and not exists (select 1 from public.engel e where e.uye = kim and e.kimi = auth.uid()) $$;

create or replace function public.topluluk_ozet() returns json language sql stable security definer set search_path = '' as $$
  with v as (select v.uye, u.ad, v.t from public.varlik v join public.uyeler u on u.id = v.uye where v.t > now() - interval '24 hours' and public.varlik_gorunur(v.uye)),
    g as (select g.id, g.uye from public.gonderi g where g.t > now() - interval '30 days' and public.gonderi_gorunur(g.id)),
    a as (select g.uye, count(*) yazi, coalesce(sum((select count(*) from public.gonderi_begeni b where b.gonderi = g.id and b.uye <> g.uye)), 0) begeni from g group by g.uye)
  select json_build_object(
    'simdi', (select coalesce(json_agg(json_build_object('id', q.uye, 'ad', q.ad) order by q.t desc), '[]') from (select * from v where t > now() - interval '5 minutes' order by t desc limit 40) q),
    'simdi_n', (select count(*) from v where t > now() - interval '5 minutes'),
    'gun', (select coalesce(json_agg(json_build_object('id', q.uye, 'ad', q.ad) order by q.t desc), '[]') from (select * from v where t <= now() - interval '5 minutes' order by t desc limit 20) q),
    'gun_n', (select count(*) from v),
    'aktif', (select coalesce(json_agg(json_build_object('id', q.uye, 'ad', q.ad, 'yazi', q.yazi, 'begeni', q.begeni) order by q.puan desc, q.ad), '[]')
      from (select a.*, u.ad, a.yazi * 2 + a.begeni as puan from a join public.uyeler u on u.id = a.uye order by puan desc, u.ad limit 5) q),
    'uye', (select count(*) from public.uyeler u where not public.yasakli(u.id)),
    'yeni', (select json_build_object('id', u.id, 'ad', u.ad) from public.uyeler u where not public.yasakli(u.id) order by u.olus desc limit 1)) $$;

-- Adın üstüne gelince açılan kart. Kütüphanesi gizli üyenin oyun bilgisi verilmez
create or replace function public.uye_kart(kim text) returns json language sql stable security definer set search_path = '' as $$
  select json_build_object('id', u.id, 'ad', u.ad, 'olus', u.olus, 'acik', u.acik,
    'simdi', coalesce(v.t > now() - interval '5 minutes', false), 't', v.t,
    'konu', (select count(*) from public.gonderi g where g.uye = u.id and g.ust is null and public.gonderi_gorunur(g.id)),
    'yanit', (select count(*) from public.gonderi g where g.uye = u.id and g.ust is not null and public.gonderi_gorunur(g.id) and public.gonderi_gorunur(g.ust)),
    'begeni', (select count(*) from public.gonderi_begeni b join public.gonderi g on g.id = b.gonderi where g.uye = u.id and b.uye <> u.id and public.gonderi_gorunur(g.id)),
    'yaz', u.id is distinct from auth.uid() and (u.mesaj or public.yonetici_mi()) and not exists (select 1 from public.engel e where e.uye = u.id and e.kimi = auth.uid()),
    'kit', case when u.acik or u.id = auth.uid() then (select json_build_object('oyun', count(*),
        'saat', coalesce(round(sum(case when jsonb_typeof(k.v -> 'h') = 'number' then least((k.v ->> 'h')::numeric, 99999) else 0 end)), 0),
        'kapak', (select coalesce(json_agg(w.oyun), '[]') from (select z.oyun from public.kutuphane z where z.uye = u.id
          order by case when jsonb_typeof(z.v -> 's') = 'number' then (z.v ->> 's')::numeric else 0 end desc, case when jsonb_typeof(z.v -> 'h') = 'number' then (z.v ->> 'h')::numeric else 0 end desc, z.oyun limit 4) w))
      from public.kutuphane k where k.uye = u.id) end)
  from public.uyeler u left join public.varlik v on v.uye = u.id and public.varlik_gorunur(u.id)
  where u.ad = kim and (not public.yasakli(u.id) or public.yonetici_mi()) $$;

do $$ declare f regprocedure; begin
  for f in select p.oid::regprocedure from pg_proc p where p.pronamespace = 'public'::regnamespace and p.proname in ('burdayim','gorunme_ayar','gidiyorum') loop
    execute format('revoke all on function %s from public, anon', f); execute format('grant execute on function %s to authenticated', f); end loop;
  for f in select p.oid::regprocedure from pg_proc p where p.pronamespace = 'public'::regnamespace and p.proname in ('topluluk_ozet','uye_kart') loop
    execute format('revoke all on function %s from public', f); execute format('grant execute on function %s to anon, authenticated', f); end loop;
  revoke all on function public.varlik_gorunur(uuid) from public, anon, authenticated; end $$;
notify pgrst, 'reload schema';

-- Denetim: iki sayı da 0 olmalı
select (select count(*) from pg_class where relnamespace = 'public'::regnamespace and relkind = 'r' and not relrowsecurity) as korumasiz_tablo,
  (select count(*) from pg_proc where pronamespace = 'public'::regnamespace and prosecdef and proconfig is null) as acik_islev;
