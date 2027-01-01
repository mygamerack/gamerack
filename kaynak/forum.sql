-- Gamerack: Forum (konular, bölümler, arama, alıntı, düzenleme, sabitleme, kilitleme, yanıt bildirimi). meydan.sql'den sonra, Supabase SQL Editor'e bütünüyle yapıştırılıp çalıştırılır.
-- Yeniden çalıştırmak zarar vermez; var olan gönderiler silinmez, "Genel sohbet" bölümünde birer konuya dönüşür.

alter table public.gonderi add column if not exists baslik text check (length(baslik) between 3 and 120),
  add column if not exists bolum text check (bolum in ('genel','oyun','oneri','haber','yardim','site')),
  add column if not exists sabit boolean not null default false,
  add column if not exists kilitli boolean not null default false,
  add column if not exists duzenli timestamptz,
  add column if not exists son timestamptz not null default now(),
  add column if not exists alinti bigint references public.gonderi on delete set null;
update public.gonderi g set baslik = rpad(left(btrim(split_part(metin, E'\n', 1)), 80), greatest(3, length(left(btrim(split_part(metin, E'\n', 1)), 80))), '.'), bolum = 'genel',
  son = coalesce((select max(y.t) from public.gonderi y where y.ust = g.id), g.t) where ust is null and baslik is null;
do $$ begin
  alter table public.gonderi drop constraint if exists gonderi_metin_check, drop constraint if exists gonderi_konu_check;
  alter table public.gonderi add constraint gonderi_metin_check check (length(metin) between 1 and 5000),
    add constraint gonderi_konu_check check ((ust is null) = (baslik is not null and bolum is not null));
end $$;
create index if not exists gonderi_son on public.gonderi (son desc) where ust is null;
create index if not exists gonderi_bolum on public.gonderi (bolum, son desc) where ust is null;
create index if not exists gonderi_oyun on public.gonderi (oyun) where oyun is not null;
create index if not exists gonderi_alinti on public.gonderi (alinti) where alinti is not null;
create table if not exists public.forum_bakis (uye uuid primary key references public.uyeler on delete cascade, t timestamptz not null default now());
alter table public.forum_bakis enable row level security;
revoke all on public.forum_bakis from anon, authenticated;

-- Aramada büyük küçük harf ve Türkçe harf farkı aranmaz
create or replace function public.duzle(x text) returns text language sql immutable set search_path = '' as $$
  select lower(translate(x, 'İIıŞşĞğÜüÖöÇç', 'iiissgguuoocc')) $$;

-- Konu listesi: sayfa başına 20. sira: son (son yanıta göre), yeni, cok (çok konuşulan), bos (yanıtsız)
create or replace function public.forum(bol text default null, sira text default 'son', aranan text default null, hangi text default null, kim text default null, atla int default 0)
returns table (id bigint, uye uuid, ad text, baslik text, ozet text, bolum text, oyun text, oyun_ad text, anketli boolean, sabit boolean, kilitli boolean, begeni bigint, yanit bigint, t timestamptz, son timestamptz, son_ad text)
language sql stable security definer set search_path = '' as $$
  with k as (select g.*, u.ad as yazan_ad, (select count(*) from public.gonderi y where y.ust = g.id and public.gonderi_gorunur(y.id)) as ys,
      (select count(*) from public.gonderi_begeni b where b.gonderi = g.id) as bs
    from public.gonderi g join public.uyeler u on u.id = g.uye
    where g.ust is null and (bol is null or g.bolum = bol) and (hangi is null or g.oyun = hangi) and (kim is null or u.ad = kim) and public.gonderi_gorunur(g.id)
      and (coalesce(btrim(aranan), '') = '' or strpos(public.duzle(g.baslik || ' ' || g.metin || ' ' || coalesce(g.oyun_ad, '')), public.duzle(left(btrim(aranan), 80))) > 0))
  select k.id, k.uye, k.yazan_ad, k.baslik, left(k.metin, 200), k.bolum, k.oyun, k.oyun_ad, k.secenek is not null, k.sabit, k.kilitli, k.bs, k.ys, k.t, k.son,
    (select u.ad from public.gonderi y join public.uyeler u on u.id = y.uye where y.ust = k.id and public.gonderi_gorunur(y.id) order by y.id desc limit 1)
  from k where sira <> 'bos' or k.ys = 0
  order by (k.sabit and sira = 'son' and coalesce(btrim(aranan), '') = '' and kim is null) desc,
    case when sira = 'cok' then k.ys * 2 + k.bs end desc, case when sira in ('yeni', 'bos') then k.t else k.son end desc, k.id desc
  limit 20 offset least(greatest(atla, 0), 2000) $$;

create or replace function public.forum_ozet() returns table (bolum text, konu bigint, yanit bigint) language sql stable security definer set search_path = '' as $$
  select g.bolum, count(*), sum((select count(*) from public.gonderi y where y.ust = g.id and public.gonderi_gorunur(y.id)))::bigint
  from public.gonderi g where g.ust is null and public.gonderi_gorunur(g.id) group by g.bolum $$;

create or replace function public.konu(hangi bigint)
returns table (id bigint, uye uuid, ad text, baslik text, metin text, bolum text, oyun text, oyun_ad text, secenek text[], oylar int[], oyum smallint, sabit boolean, kilitli boolean, begeni bigint, begendim boolean, yanit bigint, t timestamptz, duzenli timestamptz)
language sql stable security definer set search_path = '' as $$
  select g.id, g.uye, u.ad, g.baslik, g.metin, g.bolum, g.oyun, g.oyun_ad, g.secenek,
    case when g.secenek is not null then array(select count(o.uye)::int from generate_series(0, cardinality(g.secenek) - 1) n
      left join public.gonderi_oy o on o.gonderi = g.id and o.no = n and not public.yasakli(o.uye) group by n order by n) end,
    (select o.no from public.gonderi_oy o where o.gonderi = g.id and o.uye = auth.uid()), g.sabit, g.kilitli,
    (select count(*) from public.gonderi_begeni b where b.gonderi = g.id), exists (select 1 from public.gonderi_begeni b where b.gonderi = g.id and b.uye = auth.uid()),
    (select count(*) from public.gonderi y where y.ust = g.id and public.gonderi_gorunur(y.id)), g.t, g.duzenli
  from public.gonderi g join public.uyeler u on u.id = g.uye where g.id = hangi and g.ust is null and public.gonderi_gorunur(g.id) $$;

create or replace function public.konu_yanit(hangi bigint, atla int default 0, adet int default 30)
returns table (id bigint, uye uuid, ad text, metin text, begeni bigint, begendim boolean, alinti bigint, alinti_ad text, alinti_metin text, t timestamptz, duzenli timestamptz)
language sql stable security definer set search_path = '' as $$
  select g.id, g.uye, u.ad, g.metin, (select count(*) from public.gonderi_begeni b where b.gonderi = g.id),
    exists (select 1 from public.gonderi_begeni b where b.gonderi = g.id and b.uye = auth.uid()), a.id, au.ad, left(a.metin, 240), g.t, g.duzenli
  from (select * from public.gonderi x where x.ust = hangi and public.gonderi_gorunur(hangi) and public.gonderi_gorunur(x.id)
      order by x.id limit least(greatest(adet, 1), 300) offset greatest(atla, 0)) g
  join public.uyeler u on u.id = g.uye left join public.gonderi a on a.id = g.alinti and public.gonderi_gorunur(a.id) left join public.uyeler au on au.id = a.uye order by g.id $$;

create or replace function public.yazi_sart(yazi text) returns text language plpgsql immutable set search_path = '' as $$
begin yazi := regexp_replace(btrim(coalesce(yazi, ''), E' \n\r\t'), E'\n{3,}', E'\n\n', 'g');
  if yazi = '' or length(yazi) > 5000 then raise exception 'gecersiz'; end if; return yazi; end $$;
create or replace function public.baslik_sart(x text) returns text language plpgsql immutable set search_path = '' as $$
begin x := btrim(regexp_replace(coalesce(x, ''), '\s+', ' ', 'g')); if length(x) not between 3 and 120 then raise exception 'baslik_gecersiz'; end if; return x; end $$;
create or replace function public.yazi_hizi(b uuid, yazi text, kok bigint) returns void language plpgsql security definer set search_path = '' as $$
begin
  perform pg_advisory_xact_lock(hashtextextended(b::text, 8));
  if (select count(*) from public.gonderi where uye = b and t > now() - interval '1 minute') >= 4
    or (select count(*) from public.gonderi where uye = b and t > now() - interval '1 day') >= 100
    or (kok is null and (select count(*) from public.gonderi where uye = b and ust is null and t > now() - interval '1 hour') >= 5)
    or exists (select 1 from public.gonderi where uye = b and metin = yazi and ust is not distinct from kok and t > now() - interval '10 minutes')
    then raise exception 'cok_hizli'; end if; end $$;

create or replace function public.konu_ac(bas text, yazi text, bol text, hangi text default null, hangi_ad text default null, sec text[] default null)
returns bigint language plpgsql security definer set search_path = '' as $$
declare b uuid := public.uye_sart(); n bigint; s text[]; begin
  bas := public.baslik_sart(bas); yazi := public.yazi_sart(yazi);
  if bol is null or bol not in ('genel','oyun','oneri','haber','yardim','site') then raise exception 'gecersiz'; end if;
  perform public.yazi_hizi(b, yazi, null);
  if sec is not null then
    s := array(select btrim(x) from unnest(sec) with ordinality q(x, i) where btrim(coalesce(x, '')) <> '' order by i);
    if cardinality(s) not between 2 and 4 or exists (select 1 from unnest(s) x where length(x) > 60)
      or (select count(distinct lower(x)) from unnest(s) x) <> cardinality(s) then raise exception 'gecersiz'; end if;
  end if;
  insert into public.gonderi (uye, baslik, metin, bolum, oyun, oyun_ad, secenek)
    values (b, bas, yazi, bol, hangi, case when hangi is not null then left(btrim(hangi_ad), 160) end, s) returning id into n;
  return n; end $$;

create or replace function public.konu_yaz(kok bigint, yazi text, alinan bigint default null) returns bigint language plpgsql security definer set search_path = '' as $$
declare b uuid := public.uye_sart(); n bigint; k public.gonderi; begin
  yazi := public.yazi_sart(yazi);
  select * into k from public.gonderi where id = kok and ust is null for update;
  if k.id is null or not public.gonderi_gorunur(kok) or exists (select 1 from public.engel e where e.uye = k.uye and e.kimi = b) then raise exception 'gonderi_yok'; end if;
  if k.kilitli and not public.yonetici_mi() then raise exception 'konu_kilitli'; end if;
  perform public.yazi_hizi(b, yazi, kok);
  if not exists (select 1 from public.gonderi a where a.id = alinan and (a.id = kok or a.ust = kok) and public.gonderi_gorunur(a.id)) then alinan := null; end if;
  insert into public.gonderi (uye, ust, metin, alinti) values (b, kok, yazi, alinan) returning id into n;
  update public.gonderi set son = now() where id = kok;
  return n; end $$;

-- Düzenleme yalnız yazanındır. Yönetici onayı düşer: onaylı bir yazı sonradan değiştirilip denetimden kaçamaz
create or replace function public.gonderi_duzenle(hangi bigint, yazi text, bas text default null, bol text default null) returns void language plpgsql security definer set search_path = '' as $$
declare b uuid := public.uye_sart(); g public.gonderi; begin
  select * into g from public.gonderi where id = hangi and uye = b for update;
  if g.id is null then raise exception 'gonderi_yok'; end if;
  if g.duzenli > now() - interval '5 seconds' then raise exception 'cok_hizli'; end if;
  if exists (select 1 from public.gonderi k where k.id = coalesce(g.ust, g.id) and k.kilitli) and not public.yonetici_mi() then raise exception 'konu_kilitli'; end if;
  update public.gonderi set metin = public.yazi_sart(yazi), duzenli = now(), onayli = false,
    baslik = case when g.ust is null then public.baslik_sart(coalesce(bas, g.baslik)) end, bolum = case when g.ust is null then coalesce(bol, g.bolum) end where id = hangi; end $$;

create or replace function public.gonderi_sil(no bigint) returns void language plpgsql security definer set search_path = '' as $$
declare b uuid := auth.uid(); k bigint; begin
  if b is null or not public.iki_adim() then raise exception 'giris_gerek' using errcode = '42501'; end if;
  delete from public.gonderi where id = no and (uye = b or public.yonetici_mi()) returning ust into k;
  if k is not null then update public.gonderi g set son = coalesce((select max(y.t) from public.gonderi y where y.ust = k), g.t) where g.id = k; end if; end $$;

create or replace function public.yonetim_konu(hangi bigint, sabitle boolean, kilitle boolean, bol text) returns void language plpgsql security definer set search_path = '' as $$
begin perform public.yonetici_sart(); update public.gonderi set sabit = sabitle, kilitli = kilitle, bolum = bol where id = hangi and ust is null; end $$;
create or replace function public.yonetim_sikayet() returns table (id bigint, uye uuid, ad text, metin text, t timestamptz, sayi bigint, nedenler text[])
language plpgsql stable security definer set search_path = '' as $$
#variable_conflict use_column
begin
  perform public.yonetici_sart();
  return query select g.id, g.uye, u.ad, coalesce(g.baslik || E'\n', '') || g.metin, g.t, count(*), array_agg(s.neden) filter (where s.neden <> '')
    from public.sikayet s join public.gonderi g on g.id = s.gonderi join public.uyeler u on u.id = g.uye where not g.onayli
    group by g.id, u.ad order by count(*) desc, max(s.t) desc limit 100; end $$;

-- Bildirim: kendi konuna gelen ya da seni alıntılayan yanıtlar
create or replace function public.forum_bildirim() returns table (id bigint, konu bigint, baslik text, uye uuid, ad text, ozet text, alintiladi boolean, sira bigint, yeni boolean, t timestamptz)
language sql stable security definer set search_path = '' as $$
  select y.id, k.id, k.baslik, y.uye, u.ad, left(y.metin, 160), coalesce(a.uye = auth.uid(), false),
    (select count(*) from public.gonderi x where x.ust = k.id and x.id < y.id and public.gonderi_gorunur(x.id)),
    y.t > coalesce((select b.t from public.forum_bakis b where b.uye = auth.uid()), '-infinity'), y.t
  from public.gonderi y join public.gonderi k on k.id = y.ust join public.uyeler u on u.id = y.uye left join public.gonderi a on a.id = y.alinti
  where auth.uid() is not null and y.uye <> auth.uid() and (k.uye = auth.uid() or a.uye = auth.uid()) and public.gonderi_gorunur(y.id) and public.gonderi_gorunur(k.id)
  order by y.id desc limit 30 $$;
create or replace function public.forum_gordum() returns void language plpgsql security definer set search_path = '' as $$
declare b uuid := public.uye_sart(); begin insert into public.forum_bakis values (b, now()) on conflict (uye) do update set t = now(); end $$;

-- Eski akışın işlevleri kalkar: başlıksız gönderi açılamaz, kilit atlanamaz
drop function if exists public.gonder(text, text, text, text[], bigint);
drop function if exists public.akis(bigint, bigint, bigint);

do $$ declare f regprocedure; begin
  for f in select p.oid::regprocedure from pg_proc p where p.pronamespace = 'public'::regnamespace and p.proname in
    ('konu_ac','konu_yaz','gonderi_duzenle','gonderi_sil','yonetim_konu','yonetim_sikayet','forum_bildirim','forum_gordum') loop
    execute format('revoke all on function %s from public, anon', f); execute format('grant execute on function %s to authenticated', f);
  end loop;
  for f in select p.oid::regprocedure from pg_proc p where p.pronamespace = 'public'::regnamespace and p.proname in ('yazi_sart','baslik_sart','yazi_hizi','duzle') loop
    execute format('revoke all on function %s from public, anon, authenticated', f); end loop;
  for f in select p.oid::regprocedure from pg_proc p where p.pronamespace = 'public'::regnamespace and p.proname in ('forum','forum_ozet','konu','konu_yanit') loop
    execute format('revoke all on function %s from public', f); execute format('grant execute on function %s to anon, authenticated', f); end loop; end $$;
notify pgrst, 'reload schema';

-- Denetim: iki sayı da 0 olmalı
select (select count(*) from pg_class where relnamespace = 'public'::regnamespace and relkind = 'r' and not relrowsecurity) as korumasiz_tablo,
  (select count(*) from pg_proc where pronamespace = 'public'::regnamespace and prosecdef and proconfig is null) as acik_islev;
