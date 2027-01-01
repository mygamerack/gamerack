-- Gamerack: Topluluk sayfası (gönderi, yanıt, beğeni, üye anketi, günün anketi, şikâyet). Supabase SQL Editor'e bütünüyle yapıştırılıp çalıştırılır.
-- Yeniden çalıştırmak zarar vermez. Tablolara doğrudan erişim yoktur; her iş aşağıdaki denetimli işlevlerden geçer.

create table if not exists public.gonderi (
  id bigint generated always as identity primary key,
  uye uuid not null references public.uyeler on delete cascade,
  ust bigint references public.gonderi on delete cascade,
  metin text not null check (length(metin) between 1 and 1000),
  oyun text check (oyun ~ '^[a-z0-9-]{1,64}$'),
  oyun_ad text check (length(oyun_ad) between 1 and 160),
  secenek text[] check (cardinality(secenek) between 2 and 4),
  onayli boolean not null default false,
  t timestamptz not null default now());
create index if not exists gonderi_ust on public.gonderi (ust, id desc);
create index if not exists gonderi_uye on public.gonderi (uye, t desc);
create table if not exists public.gonderi_begeni (
  gonderi bigint not null references public.gonderi on delete cascade,
  uye uuid not null references public.uyeler on delete cascade, primary key (gonderi, uye));
create index if not exists gonderi_begeni_uye on public.gonderi_begeni (uye);
create table if not exists public.gonderi_oy (
  gonderi bigint not null references public.gonderi on delete cascade,
  uye uuid not null references public.uyeler on delete cascade,
  no smallint not null check (no between 0 and 3), primary key (gonderi, uye));
create index if not exists gonderi_oy_uye on public.gonderi_oy (uye);
create table if not exists public.anket_oy (
  anket text not null check (anket ~ '^g\d{4}-\d\d-\d\d$'),
  uye uuid not null references public.uyeler on delete cascade,
  no smallint not null check (no between 0 and 3), primary key (anket, uye));
create index if not exists anket_oy_uye on public.anket_oy (uye);
create table if not exists public.sikayet (
  gonderi bigint not null references public.gonderi on delete cascade,
  uye uuid not null references public.uyeler on delete cascade,
  neden text not null default '' check (length(neden) <= 300),
  t timestamptz not null default now(), primary key (gonderi, uye));
create index if not exists sikayet_uye on public.sikayet (uye, t desc);

do $$ declare x text; begin
  foreach x in array array['gonderi','gonderi_begeni','gonderi_oy','anket_oy','sikayet'] loop
    execute format('alter table public.%I enable row level security', x);
    execute format('revoke all on public.%I from anon, authenticated', x);
  end loop; end $$;

-- Bir gönderi kime görünür: yasaklı üyeninki ve engellediğin üyeninki görünmez. Üç ayrı üye şikâyet ederse yönetici bakana kadar gizlenir
create or replace function public.gonderi_gorunur(no bigint) returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.gonderi g where g.id = no and not public.yasakli(g.uye)
    and not exists (select 1 from public.engel e where e.uye = auth.uid() and e.kimi = g.uye)
    and (g.onayli or g.uye = auth.uid() or (select count(*) from public.sikayet s where s.gonderi = g.id) < 3 or public.yonetici_mi())) $$;

-- Akış: ust boşsa ana gönderiler (yeniden eskiye), doluysa o gönderinin yanıtları (eskiden yeniye)
create or replace function public.akis(once bigint default null, kok bigint default null, tek bigint default null)
returns table (id bigint, uye uuid, ad text, metin text, oyun text, oyun_ad text, secenek text[], oylar int[], oyum smallint, begeni bigint, begendim boolean, yanit bigint, t timestamptz)
language sql stable security definer set search_path = '' as $$
  select g.id, g.uye, u.ad, g.metin, g.oyun, g.oyun_ad, g.secenek,
    case when g.secenek is not null then array(select count(o.uye)::int from generate_series(0, cardinality(g.secenek) - 1) n
      left join public.gonderi_oy o on o.gonderi = g.id and o.no = n and not public.yasakli(o.uye) group by n order by n) end,
    (select o.no from public.gonderi_oy o where o.gonderi = g.id and o.uye = auth.uid()),
    (select count(*) from public.gonderi_begeni b where b.gonderi = g.id),
    exists (select 1 from public.gonderi_begeni b where b.gonderi = g.id and b.uye = auth.uid()),
    (select count(*) from public.gonderi y where y.ust = g.id and public.gonderi_gorunur(y.id)), g.t
  from (select * from public.gonderi x where case when tek is not null then x.id = tek when kok is not null then x.ust = kok else x.ust is null end
      and (once is null or x.id < once) and public.gonderi_gorunur(x.id) and (kok is null or public.gonderi_gorunur(kok))
      order by case when kok is null then -x.id else x.id end limit case when kok is null then 20 else 200 end) g
  join public.uyeler u on u.id = g.uye order by case when kok is null then -g.id else g.id end $$;

create or replace function public.gonder(yazi text, hangi text default null, hangi_ad text default null, sec text[] default null, kok bigint default null)
returns bigint language plpgsql security definer set search_path = '' as $$
declare b uuid := public.uye_sart(); n bigint; s text[]; begin
  yazi := regexp_replace(btrim(coalesce(yazi, ''), E' \n\r\t'), E'\n{3,}', E'\n\n', 'g');
  if yazi = '' or length(yazi) > 1000 then raise exception 'gecersiz'; end if;
  perform pg_advisory_xact_lock(hashtextextended(b::text, 8));
  if (select count(*) from public.gonderi where uye = b and t > now() - interval '1 minute') >= 4
    or (select count(*) from public.gonderi where uye = b and t > now() - interval '1 day') >= 100
    or (kok is null and (select count(*) from public.gonderi where uye = b and ust is null and t > now() - interval '1 hour') >= 10)
    or exists (select 1 from public.gonderi where uye = b and metin = yazi and ust is not distinct from kok and t > now() - interval '10 minutes')
    then raise exception 'cok_hizli'; end if;
  if kok is not null then
    if not public.gonderi_gorunur(kok) or not exists (select 1 from public.gonderi where id = kok and ust is null)
      or exists (select 1 from public.gonderi g join public.engel e on e.uye = g.uye and e.kimi = b where g.id = kok) then raise exception 'gonderi_yok'; end if;
    sec := null; hangi := null;
  end if;
  if sec is not null then
    s := array(select btrim(x) from unnest(sec) with ordinality q(x, i) where btrim(coalesce(x, '')) <> '' order by i);
    if cardinality(s) not between 2 and 4 or exists (select 1 from unnest(s) x where length(x) > 60)
      or (select count(distinct lower(x)) from unnest(s) x) <> cardinality(s) then raise exception 'gecersiz'; end if;
  end if;
  insert into public.gonderi (uye, ust, metin, oyun, oyun_ad, secenek)
    values (b, kok, yazi, hangi, case when hangi is not null then left(btrim(hangi_ad), 160) end, s) returning id into n;
  return n; end $$;

create or replace function public.gonderi_sil(no bigint) returns void language plpgsql security definer set search_path = '' as $$
declare b uuid := auth.uid(); begin
  if b is null or not public.iki_adim() then raise exception 'giris_gerek' using errcode = '42501'; end if;
  delete from public.gonderi where id = no and (uye = b or public.yonetici_mi()); end $$;
create or replace function public.gonderi_begen(no bigint, durum boolean) returns void language plpgsql security definer set search_path = '' as $$
declare b uuid := public.uye_sart(); begin
  if not public.gonderi_gorunur(no) then raise exception 'gonderi_yok'; end if;
  if durum then insert into public.gonderi_begeni values (no, b) on conflict do nothing; else delete from public.gonderi_begeni where gonderi = no and uye = b; end if; end $$;
create or replace function public.gonderi_oyla(hangi bigint, sira int) returns void language plpgsql security definer set search_path = '' as $$
declare b uuid := public.uye_sart(); begin
  if not public.gonderi_gorunur(hangi) or not exists (select 1 from public.gonderi where id = hangi and sira >= 0 and sira < cardinality(secenek)) then raise exception 'gonderi_yok'; end if;
  insert into public.gonderi_oy values (hangi, b, sira) on conflict (gonderi, uye) do update set no = excluded.no; end $$;

-- Günün anketi: soru sitenin haber.json dosyasındadır; burada yalnız oylar durur. Bir ankete yayınlandıktan sonraki 7 gün oy verilir
create or replace function public.anket_oyla(hangi text, sira int) returns void language plpgsql security definer set search_path = '' as $$
declare b uuid := public.uye_sart(); begin
  if hangi !~ '^g20\d\d-(0[1-9]|1[0-2])-(0[1-9]|[12]\d|3[01])$' or sira not between 0 and 3 or to_date(substr(hangi, 2), 'YYYY-MM-DD') not between current_date - 7 and current_date + 1
    then raise exception 'anket_kapali'; end if;
  insert into public.anket_oy values (hangi, b, sira) on conflict (anket, uye) do update set no = excluded.no; end $$;
create or replace function public.anket_sonuc(hangiler text[]) returns table (anket text, oylar int[], oyum smallint)
language sql stable security definer set search_path = '' as $$
  select a, array(select count(o.uye)::int from generate_series(0, 3) n left join public.anket_oy o on o.anket = a and o.no = n and not public.yasakli(o.uye) group by n order by n),
    (select o.no from public.anket_oy o where o.anket = a and o.uye = auth.uid())
  from unnest(hangiler[1:60]) a $$;

-- Şikâyet ve yönetim
create or replace function public.gonderi_sikayet(hangi bigint, yazi text default '') returns void language plpgsql security definer set search_path = '' as $$
declare b uuid := public.uye_sart(); begin
  if (select count(*) from public.sikayet where uye = b and t > now() - interval '1 day') >= 20 then raise exception 'cok_hizli'; end if;
  if not exists (select 1 from public.gonderi where id = hangi and uye <> b) then raise exception 'gonderi_yok'; end if;
  insert into public.sikayet (gonderi, uye, neden) values (hangi, b, left(btrim(coalesce(yazi, '')), 300)) on conflict do nothing; end $$;
create or replace function public.yonetim_sikayet() returns table (id bigint, uye uuid, ad text, metin text, t timestamptz, sayi bigint, nedenler text[])
language plpgsql stable security definer set search_path = '' as $$
#variable_conflict use_column
begin
  perform public.yonetici_sart();
  return query select g.id, g.uye, u.ad, g.metin, g.t, count(*), array_agg(s.neden) filter (where s.neden <> '')
    from public.sikayet s join public.gonderi g on g.id = s.gonderi join public.uyeler u on u.id = g.uye where not g.onayli
    group by g.id, u.ad order by count(*) desc, max(s.t) desc limit 100; end $$;
create or replace function public.yonetim_onayla(hangi bigint) returns void language plpgsql security definer set search_path = '' as $$
begin perform public.yonetici_sart(); update public.gonderi set onayli = true where id = hangi; delete from public.sikayet where gonderi = hangi; end $$;

-- İzinler: okumak herkese açık, yazmak giriş ister
do $$ declare f regprocedure; begin
  for f in select p.oid::regprocedure from pg_proc p where p.pronamespace = 'public'::regnamespace and p.proname in
    ('gonder','gonderi_sil','gonderi_begen','gonderi_oyla','anket_oyla','gonderi_sikayet','yonetim_sikayet','yonetim_onayla') loop
    execute format('revoke all on function %s from public, anon', f); execute format('grant execute on function %s to authenticated', f);
  end loop; end $$;
revoke all on function public.gonderi_gorunur(bigint) from public, anon, authenticated;
revoke all on function public.akis(bigint, bigint, bigint), public.anket_sonuc(text[]) from public;
grant execute on function public.akis(bigint, bigint, bigint), public.anket_sonuc(text[]) to anon, authenticated;
notify pgrst, 'reload schema';

-- Denetim: iki sayı da 0 olmalı
select (select count(*) from pg_class where relnamespace = 'public'::regnamespace and relkind = 'r' and not relrowsecurity) as korumasiz_tablo,
  (select count(*) from pg_proc where pronamespace = 'public'::regnamespace and prosecdef and proconfig is null) as acik_islev;
