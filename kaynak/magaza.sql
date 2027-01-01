-- Gamerack: mağaza fiyatları. Ziyaretçinin tarayıcısı CheapShark'a ulaşamazsa fiyat, oyunun Fiyat sekmesi açılınca buradan istenir. Supabase SQL Editor'e bütünüyle yapıştırılıp çalıştırılır. Yeniden çalıştırmak zarar vermez.
create schema if not exists extensions;
create extension if not exists http with schema extensions;

-- Kısa süreli önbellek: aynı oyun bir saat içinde ikinci kez sorulmaz, eskiyen satır silinir. Kimin sorduğu tutulmaz
create table if not exists public.magaza (ad text primary key, t timestamptz not null default now(), v jsonb);
create index if not exists magaza_t on public.magaza (t);
alter table public.magaza enable row level security;
revoke all on public.magaza from anon, authenticated;

-- steam: Steam numarası ya da boş; baslik: oyunun tam adı. Yalnız bu iki değer CheapShark'a gider, adres sabittir
create or replace function public.magaza_fiyat(steam bigint default null, baslik text default null) returns jsonb
language plpgsql security definer set search_path = '' set statement_timeout = '8s' as $$
declare k text; u text; r extensions.http_response; j jsonb; b jsonb; begin
  if steam is not null then
    if steam not between 1 and 99999999 then raise exception 'gecersiz'; end if;
    k := 's' || steam; u := 'steamAppID=' || steam;
  else
    baslik := btrim(baslik); if baslik is null or length(baslik) not between 1 and 120 or baslik ~ '[[:cntrl:]]' then raise exception 'gecersiz'; end if;
    k := 'b' || lower(baslik); u := 'exact=1&title=' || extensions.urlencode(baslik::varchar);
  end if;
  select m.v into b from public.magaza m where m.ad = k and m.t > now() - interval '1 hour' and m.v is not null; if found then return b; end if;
  -- Aynı anda tek istek çıkar; dakikada en çok 20, son 10 dakikada CheapShark "yavaşla" dediyse hiç
  if not pg_try_advisory_xact_lock(7203117) then raise exception 'mesgul'; end if;
  delete from public.magaza m where m.t < now() - interval '1 hour';
  if exists (select 1 from public.magaza m where m.ad = '!dur' and m.t > now() - interval '10 minutes')
    or (select count(*) from public.magaza m where m.t > now() - interval '1 minute') >= 20 then raise exception 'mesgul'; end if;
  perform extensions.http_set_curlopt('CURLOPT_TIMEOUT_MS', '5000');
  begin
    r := extensions.http(('GET', 'https://www.cheapshark.com/api/1.0/deals?pageSize=60&' || u, array[extensions.http_header('User-Agent', 'Gamerack/1.0 (+https://gamerack.org)')], null, null)::extensions.http_request);
  exception when others then r := null; end;
  if r.status = 429 then insert into public.magaza as m (ad) values ('!dur') on conflict (ad) do update set t = now(); return jsonb_build_object('hata', 429); end if;
  begin j := r.content::jsonb; exception when others then j := null; end;
  if r.status is distinct from 200 or jsonb_typeof(j) is distinct from 'array' then
    insert into public.magaza as m (ad) values (k) on conflict (ad) do update set t = now(), v = null; return jsonb_build_object('hata', coalesce(r.status, 0)); end if;
  select coalesce(jsonb_agg(jsonb_build_object('storeID', x -> 'storeID', 'gameID', x -> 'gameID', 'steamAppID', x -> 'steamAppID', 'dealID', x -> 'dealID', 'salePrice', x -> 'salePrice', 'normalPrice', x -> 'normalPrice', 'releaseDate', x -> 'releaseDate')), '[]') into j from jsonb_array_elements(j) x;
  insert into public.magaza as m (ad, v) values (k, j) on conflict (ad) do update set t = now(), v = excluded.v;
  return j; end $$;
revoke all on function public.magaza_fiyat(bigint, text) from public; grant execute on function public.magaza_fiyat(bigint, text) to anon, authenticated;
-- Eklentinin kendi işlevleri siteden çağrılamaz; yalnız yukarıdaki işlev kullanır
do $$ declare f regprocedure; begin
  for f in select p.oid::regprocedure from pg_proc p join pg_depend d on d.objid = p.oid and d.deptype = 'e' join pg_extension e on e.oid = d.refobjid where e.extname = 'http' loop
    begin execute format('revoke all on function %s from public, anon, authenticated', f); exception when insufficient_privilege then null; end; end loop; end $$;
notify pgrst, 'reload schema';

-- Deneme: ikisi de 0 olmalı. cevap 0 değilse CheapShark'ın verdiği hata numarasıdır
select (select count(*) from pg_proc p where p.pronamespace = 'public'::regnamespace and p.proname = 'magaza_fiyat' and not has_function_privilege('anon', p.oid, 'execute')) as eksik,
  (select case when jsonb_typeof(q) = 'array' then 0 when q ->> 'hata' = '0' then -1 else (q ->> 'hata')::int end from public.magaza_fiyat(3159330) q) as cevap;
