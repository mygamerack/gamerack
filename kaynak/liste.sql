-- Gamerack: üye listeleri. basari.sql'den sonra, Supabase SQL Editor'e bütünüyle yapıştırılıp çalıştırılır. Yeniden çalıştırmak zarar vermez; var olan listeler kalır.
-- Tablolara doğrudan erişim yoktur; her iş aşağıdaki denetimli işlevlerden geçer.
create table if not exists public.liste (
  id bigint generated always as identity primary key,
  uye uuid not null references public.uyeler on delete cascade,
  baslik text not null check (length(baslik) between 3 and 120),
  aciklama text not null default '' check (length(aciklama) <= 600),
  oyunlar jsonb not null check (jsonb_typeof(oyunlar) = 'array' and jsonb_array_length(oyunlar) between 1 and 50),
  sirali boolean not null default true,
  onayli boolean not null default false,
  t timestamptz not null default now(),
  g timestamptz not null default now());
create index if not exists liste_uye on public.liste (uye, t desc);
create table if not exists public.liste_begeni (
  liste bigint not null references public.liste on delete cascade,
  uye uuid not null references public.uyeler on delete cascade, primary key (liste, uye));
create index if not exists liste_begeni_uye on public.liste_begeni (uye);
create table if not exists public.liste_sikayet (
  liste bigint not null references public.liste on delete cascade,
  uye uuid not null references public.uyeler on delete cascade,
  neden text not null default '' check (length(neden) <= 300),
  t timestamptz not null default now(), primary key (liste, uye));
create index if not exists liste_sikayet_uye on public.liste_sikayet (uye, t desc);
do $$ declare x text; begin
  foreach x in array array['liste','liste_begeni','liste_sikayet'] loop
    execute format('alter table public.%I enable row level security', x);
    execute format('revoke all on public.%I from anon, authenticated', x);
  end loop; end $$;

-- Yasaklı üyenin ve engellediğin üyenin listesi görünmez. Üç ayrı üye bildirirse yönetici bakana kadar gizlenir
create or replace function public.liste_gorunur(no bigint) returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.liste l where l.id = no and not public.yasakli(l.uye)
    and not exists (select 1 from public.engel e where e.uye = auth.uid() and e.kimi = l.uye)
    and (l.onayli or l.uye = auth.uid() or (select count(*) from public.liste_sikayet s where s.liste = l.id) < 3 or public.yonetici_mi())) $$;

-- hangi doluysa tek liste bütün oyunlarıyla, boşsa liste listesi ilk beş oyunla gelir. bildirim sayısını yalnız yönetici görür
create or replace function public.listeler(hangi bigint default null, kim text default null, sira text default 'yeni', aranan text default null, atla int default 0)
returns table (id bigint, uye uuid, ad text, baslik text, aciklama text, oyunlar jsonb, adet int, sirali boolean, begeni bigint, begendim boolean, t timestamptz, duzenli boolean, bildirim bigint, nedenler text[])
language sql stable security definer set search_path = '' as $$
  with a as (select public.yonetici_mi() as y), k as (
    select l.*, u.ad as yazan, (select count(*) from public.liste_begeni b where b.liste = l.id) as bg
    from public.liste l join public.uyeler u on u.id = l.uye
    where (hangi is null or l.id = hangi) and (kim is null or u.ad = kim)
      and (coalesce(btrim(aranan), '') = '' or strpos(public.ad_kok(l.baslik || ' ' || u.ad), public.ad_kok(left(btrim(aranan), 80))) > 0)
      and public.liste_gorunur(l.id))
  select k.id, k.uye, k.yazan, k.baslik, case when hangi is null then left(k.aciklama, 160) else k.aciklama end,
    case when hangi is null then (select jsonb_agg(z.x order by z.i) from jsonb_array_elements(k.oyunlar) with ordinality z(x, i) where z.i <= 5) else k.oyunlar end,
    jsonb_array_length(k.oyunlar), k.sirali, k.bg, exists (select 1 from public.liste_begeni b where b.liste = k.id and b.uye = auth.uid()), k.t, k.g > k.t + interval '5 minutes',
    case when a.y and not k.onayli then (select count(*) from public.liste_sikayet s where s.liste = k.id) else 0 end,
    case when a.y and not k.onayli then array(select s.neden from public.liste_sikayet s where s.liste = k.id and s.neden <> '') end
  from k, a order by case when sira = 'cok' then k.bg end desc nulls last, k.id desc
  limit 24 offset greatest(0, least(coalesce(atla, 0), 5000)) $$;

create or replace function public.liste_kaydet(bas text, metin text, oyun jsonb, sirala boolean, hangi bigint default null) returns bigint language plpgsql security definer set search_path = '' as $$
declare b uuid := public.uye_sart(); n bigint; o jsonb; begin
  bas := public.baslik_sart(bas);
  metin := regexp_replace(btrim(coalesce(metin, ''), E' \n\r\t'), E'\n{3,}', E'\n\n', 'g');
  if length(metin) > 600 or oyun is null or jsonb_typeof(oyun) <> 'array' or octet_length(oyun::text) > 20000 then raise exception 'gecersiz'; end if;
  if jsonb_array_length(oyun) not between 1 and 50 then raise exception 'gecersiz'; end if;
  -- Her oyun yalnız [kimlik, ad] olarak saklanır; fazlası atılır
  if exists (select 1 from jsonb_array_elements(oyun) x where jsonb_typeof(x) <> 'array' or coalesce(x ->> 0, '') !~ '^[a-z0-9-]{1,64}$' or length(btrim(coalesce(x ->> 1, ''))) not between 1 and 160)
    or (select count(distinct x ->> 0) from jsonb_array_elements(oyun) x) <> jsonb_array_length(oyun) then raise exception 'gecersiz'; end if;
  select jsonb_agg(jsonb_build_array(x ->> 0, btrim(x ->> 1)) order by i) into o from jsonb_array_elements(oyun) with ordinality q(x, i);
  perform pg_advisory_xact_lock(hashtextextended(b::text, 9));
  if hangi is not null then
    if exists (select 1 from public.liste where id = hangi and uye = b and g > now() - interval '3 seconds' and g > t) then raise exception 'cok_hizli'; end if;
    update public.liste set baslik = bas, aciklama = metin, oyunlar = o, sirali = coalesce(sirala, true), onayli = false, g = now() where id = hangi and uye = b returning id into n;
    if n is null then raise exception 'liste_yok'; end if;
    return n;
  end if;
  if (select count(*) from public.liste where uye = b) >= 50 then raise exception 'liste_cok'; end if;
  if (select count(*) from public.liste where uye = b and t > now() - interval '1 hour') >= 6 then raise exception 'cok_hizli'; end if;
  insert into public.liste (uye, baslik, aciklama, oyunlar, sirali) values (b, bas, metin, o, coalesce(sirala, true)) returning id into n;
  return n; end $$;
create or replace function public.liste_sil(hangi bigint) returns void language plpgsql security definer set search_path = '' as $$
declare b uuid := auth.uid(); begin
  if b is null or not public.iki_adim() then raise exception 'giris_gerek' using errcode = '42501'; end if;
  delete from public.liste where id = hangi and (uye = b or public.yonetici_mi()); end $$;
create or replace function public.liste_begen(hangi bigint, durum boolean) returns void language plpgsql security definer set search_path = '' as $$
declare b uuid := public.uye_sart(); begin
  if not public.liste_gorunur(hangi) then raise exception 'liste_yok'; end if;
  if durum then insert into public.liste_begeni values (hangi, b) on conflict do nothing; else delete from public.liste_begeni where liste = hangi and uye = b; end if; end $$;
create or replace function public.liste_bildir(hangi bigint, yazi text default '') returns void language plpgsql security definer set search_path = '' as $$
declare b uuid := public.uye_sart(); begin
  if (select count(*) from public.liste_sikayet where uye = b and t > now() - interval '1 day') >= 20 then raise exception 'cok_hizli'; end if;
  if not exists (select 1 from public.liste where id = hangi and uye <> b) then raise exception 'liste_yok'; end if;
  insert into public.liste_sikayet (liste, uye, neden) values (hangi, b, left(btrim(coalesce(yazi, '')), 300)) on conflict do nothing; end $$;
create or replace function public.yonetim_liste_onayla(hangi bigint) returns void language plpgsql security definer set search_path = '' as $$
begin perform public.yonetici_sart(); update public.liste set onayli = true where id = hangi; delete from public.liste_sikayet where liste = hangi; end $$;

-- İzinler: okumak herkese açık, yazmak giriş ister
do $$ declare f regprocedure; begin
  for f in select p.oid::regprocedure from pg_proc p where p.pronamespace = 'public'::regnamespace and p.proname in ('liste_kaydet','liste_sil','liste_begen','liste_bildir','yonetim_liste_onayla') loop
    execute format('revoke all on function %s from public, anon', f); execute format('grant execute on function %s to authenticated', f); end loop; end $$;
revoke all on function public.liste_gorunur(bigint) from public, anon, authenticated;
revoke all on function public.listeler(bigint, text, text, text, int) from public; grant execute on function public.listeler(bigint, text, text, text, int) to anon, authenticated;
notify pgrst, 'reload schema';

-- Denetim: iki sayı da 0 olmalı
select (select count(*) from pg_class where relnamespace = 'public'::regnamespace and relkind = 'r' and not relrowsecurity) as korumasiz_tablo,
  (select count(*) from pg_proc where pronamespace = 'public'::regnamespace and prosecdef and proconfig is null) as acik_islev;
