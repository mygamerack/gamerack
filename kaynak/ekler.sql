-- Gamerack: yılın ödülleri, oyun arkadaşı ilanları ve yıllık hedefler. arkadas.sql'den sonra, Supabase SQL Editor'e bütünüyle yapıştırılıp çalıştırılır. Yeniden çalıştırmak zarar vermez; var olan oy, ilan ve hedefler kalır.
-- Tablolara doğrudan erişim yoktur; her iş aşağıdaki denetimli işlevlerden geçer. Oyun adı saklanmaz, yalnız arşiv numarası saklanır.
create table if not exists public.odul_oy (
  yil int not null check (yil between 2026 and 2100), dal text not null check (dal in ('yil','hikaye','sanat','muzik','bagimsiz','ortak','surpriz','devam')),
  uye uuid not null references public.uyeler on delete cascade, oyun text not null check (oyun ~ '^[a-z0-9-]{1,64}$'),
  t timestamptz not null default now(), primary key (yil, dal, uye));
create index if not exists odul_oy_uye on public.odul_oy (uye);
create table if not exists public.ilan (
  id bigint generated always as identity primary key, uye uuid not null references public.uyeler on delete cascade,
  oyun text not null check (oyun ~ '^[a-z0-9-]{1,64}$'), plat text not null check (plat in ('hep','pc','ps','xb','sw','tel')),
  kisi int not null check (kisi between 1 and 9), zaman text not null check (zaman in ('hep','gunduz','aksam','gece','hafta')),
  mesaj text not null default '' check (length(mesaj) <= 200), onayli boolean not null default false,
  t timestamptz not null default now(), biter timestamptz not null, bak timestamptz not null default now());
create index if not exists ilan_biter on public.ilan (biter desc);
create index if not exists ilan_uye on public.ilan (uye, t desc);
create table if not exists public.ilan_katilan (ilan bigint not null references public.ilan on delete cascade, uye uuid not null references public.uyeler on delete cascade,
  t timestamptz not null default now(), primary key (ilan, uye));
create index if not exists ilan_katilan_uye on public.ilan_katilan (uye, t desc);
create table if not exists public.ilan_sikayet (ilan bigint not null references public.ilan on delete cascade, uye uuid not null references public.uyeler on delete cascade,
  neden text not null default '' check (length(neden) <= 300), t timestamptz not null default now(), primary key (ilan, uye));
create index if not exists ilan_sikayet_uye on public.ilan_sikayet (uye, t desc);
create table if not exists public.hedef (uye uuid not null references public.uyeler on delete cascade, yil int not null check (yil between 2026 and 2100), n int not null check (n between 1 and 365), primary key (uye, yil));
do $$ declare x text; begin
  foreach x in array array['odul_oy','ilan','ilan_katilan','ilan_sikayet','hedef'] loop
    execute format('alter table public.%I enable row level security', x);
    execute format('revoke all on public.%I from anon, authenticated', x);
  end loop; end $$;

-- ---- Ödüller. Oylama her yıl 1 Aralık'ta kendiliğinden açılır, 31 Ocak gecesi kapanır (Türkiye saati)
create or replace function public.odul_acik() returns int language sql stable set search_path = '' as $$
  select case extract(month from x)::int when 12 then extract(year from x)::int when 1 then extract(year from x)::int - 1 end from (select now() at time zone 'Europe/Istanbul' as x) q $$;
create or replace function public.odul_ver(hangi_dal text, hangi text default null) returns void language plpgsql security definer set search_path = '' as $$
declare b uuid := public.uye_sart(); y int := public.odul_acik(); begin
  if y is null then raise exception 'oylama_kapali'; end if;
  if coalesce(hangi_dal, '') not in ('yil','hikaye','sanat','muzik','bagimsiz','ortak','surpriz','devam') or coalesce(hangi, 'x') !~ '^[a-z0-9-]{1,64}$' then raise exception 'gecersiz'; end if;
  if hangi is null then delete from public.odul_oy where yil = y and dal = hangi_dal and uye = b;
  else insert into public.odul_oy (yil, dal, uye, oyun) values (y, hangi_dal, b, hangi) on conflict (yil, dal, uye) do update set oyun = excluded.oyun, t = now(); end if; end $$;
-- Beş oya ulaşmayan dalda yalnız oy sayısı verilir
create or replace function public.odul_sonuc(y int) returns table (dal text, oyun text, oy bigint, toplam bigint) language sql stable security definer set search_path = '' as $$
  with o as (select o.dal, o.oyun, count(*) as oy from public.odul_oy o where o.yil = y and not public.yasakli(o.uye) group by o.dal, o.oyun),
    s as (select o.*, sum(o.oy) over (partition by o.dal)::bigint as toplam, row_number() over (partition by o.dal order by o.oy desc, o.oyun) as sira from o)
  select s.dal, case when s.toplam >= 5 then s.oyun end, case when s.toplam >= 5 then s.oy end, s.toplam from s where s.sira <= case when s.toplam >= 5 then 8 else 1 end order by s.dal, s.sira $$;
create or replace function public.odul_oylarim(y int) returns table (dal text, oyun text) language sql stable security definer set search_path = '' as $$
  select o.dal, o.oyun from public.odul_oy o where o.yil = y and o.uye = auth.uid() and (select public.iki_adim()) $$;

-- ---- Oyun arkadaşı ilanları. Süresi dolan ilan kendiliğinden görünmez olur; üç üye bildirirse yönetici bakana kadar gizlenir
create or replace function public.ilan_gorunur(no bigint) returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.ilan l where l.id = no and l.biter > now() and not public.yasakli(l.uye)
    and not exists (select 1 from public.engel e where (e.uye = auth.uid() and e.kimi = l.uye) or (e.uye = l.uye and e.kimi = auth.uid()))
    and (l.onayli or l.uye = auth.uid() or (select count(*) from public.ilan_sikayet s where s.ilan = l.id) < 3 or public.yonetici_mi())) $$;
-- Katılanların adını yalnız ilanı açan ve katılanlar görür. bildirim sayısını yalnız yönetici görür
create or replace function public.ilanlar(hangi_oyun text default null, hangi_plat text default null, benim boolean default false, atla int default 0)
returns table (id bigint, uye uuid, ad text, oyun text, plat text, kisi int, zaman text, mesaj text, t timestamptz, biter timestamptz, katilan bigint, katildim boolean, isimler jsonb, bildirim bigint, nedenler text[])
language sql stable security definer set search_path = '' as $$
  with a as (select public.yonetici_mi() as y), k as (
    select l.*, u.ad as yazan, exists (select 1 from public.ilan_katilan x where x.ilan = l.id and x.uye = auth.uid()) as ben
    from public.ilan l join public.uyeler u on u.id = l.uye
    where l.biter > now() and (hangi_oyun is null or l.oyun = hangi_oyun) and (hangi_plat is null or l.plat in (hangi_plat, 'hep')) and public.ilan_gorunur(l.id)
      and (not benim or l.uye = auth.uid() or exists (select 1 from public.ilan_katilan x where x.ilan = l.id and x.uye = auth.uid())))
  select k.id, k.uye, k.yazan, k.oyun, k.plat, k.kisi, k.zaman, k.mesaj, k.t, k.biter, (select count(*) from public.ilan_katilan x where x.ilan = k.id), k.ben,
    case when k.ben or k.uye = auth.uid() then (select jsonb_agg(jsonb_build_object('id', u.id, 'ad', u.ad) order by x.t) from public.ilan_katilan x join public.uyeler u on u.id = x.uye where x.ilan = k.id) end,
    case when a.y and not k.onayli then (select count(*) from public.ilan_sikayet s where s.ilan = k.id) else 0 end,
    case when a.y and not k.onayli then array(select s.neden from public.ilan_sikayet s where s.ilan = k.id and s.neden <> '') end
  from k, a order by k.id desc limit 24 offset greatest(0, least(coalesce(atla, 0), 5000)) $$;
create or replace function public.ilan_ac(hangi_oyun text, hangi_plat text, kac int, ne_zaman text, yazi text, gun int) returns bigint language plpgsql security definer set search_path = '' as $$
declare b uuid := public.uye_sart(); n bigint; begin
  yazi := regexp_replace(btrim(coalesce(yazi, '')), '\s+', ' ', 'g');
  if coalesce(hangi_oyun, '') !~ '^[a-z0-9-]{1,64}$' or coalesce(hangi_plat, '') not in ('hep','pc','ps','xb','sw','tel') or coalesce(kac, 0) not between 1 and 9
    or coalesce(ne_zaman, '') not in ('hep','gunduz','aksam','gece','hafta') or length(yazi) > 200 or coalesce(gun, 0) not in (1, 3, 7) then raise exception 'gecersiz'; end if;
  perform pg_advisory_xact_lock(hashtextextended(b::text, 11));
  if (select count(*) from public.ilan where uye = b and biter > now()) >= 3 then raise exception 'ilan_cok'; end if;
  if (select count(*) from public.ilan where uye = b and t > now() - interval '1 day') >= 10 then raise exception 'cok_hizli'; end if;
  delete from public.ilan where biter < now() - interval '30 days';
  insert into public.ilan (uye, oyun, plat, kisi, zaman, mesaj, biter) values (b, hangi_oyun, hangi_plat, kac, ne_zaman, yazi, now() + make_interval(days => gun)) returning id into n;
  return n; end $$;
-- Sahibi kapatınca biter; satır günlük sınır sayılabilsin diye bir ay durur
create or replace function public.ilan_kapat(hangi bigint) returns void language plpgsql security definer set search_path = '' as $$
declare b uuid := auth.uid(); begin
  if b is null or not public.iki_adim() then raise exception 'giris_gerek' using errcode = '42501'; end if;
  update public.ilan set biter = now() where id = hangi and biter > now() and (uye = b or public.yonetici_mi()); end $$;
create or replace function public.ilan_katil(hangi bigint, durum boolean) returns void language plpgsql security definer set search_path = '' as $$
declare b uuid := public.uye_sart(); k int; begin
  if durum is null then raise exception 'gecersiz'; end if;
  if not durum then delete from public.ilan_katilan where ilan = hangi and uye = b; return; end if;
  select l.kisi into k from public.ilan l where l.id = hangi and l.uye <> b and public.ilan_gorunur(l.id) for update;
  if k is null then raise exception 'ilan_yok'; end if;
  if exists (select 1 from public.ilan_katilan where ilan = hangi and uye = b) then return; end if;
  if (select count(*) from public.ilan_katilan where ilan = hangi) >= k then raise exception 'ilan_dolu'; end if;
  if (select count(*) from public.ilan_katilan where uye = b and t > now() - interval '1 hour') >= 20 then raise exception 'cok_hizli'; end if;
  insert into public.ilan_katilan (ilan, uye) values (hangi, b); end $$;
create or replace function public.ilan_bildir(hangi bigint, yazi text default '') returns void language plpgsql security definer set search_path = '' as $$
declare b uuid := public.uye_sart(); begin
  if (select count(*) from public.ilan_sikayet where uye = b and t > now() - interval '1 day') >= 20 then raise exception 'cok_hizli'; end if;
  if not exists (select 1 from public.ilan where id = hangi and uye <> b) then raise exception 'ilan_yok'; end if;
  insert into public.ilan_sikayet (ilan, uye, neden) values (hangi, b, left(btrim(coalesce(yazi, '')), 300)) on conflict do nothing; end $$;
create or replace function public.yonetim_ilan_onayla(hangi bigint) returns void language plpgsql security definer set search_path = '' as $$
begin perform public.yonetici_sart(); update public.ilan set onayli = true where id = hangi; delete from public.ilan_sikayet where ilan = hangi; end $$;
-- Zil: açtığım ilanlara katılanlar
create or replace function public.ilan_bildirim() returns table (ilan bigint, oyun text, id uuid, ad text, t timestamptz, yeni boolean) language sql stable security definer set search_path = '' as $$
  select l.id, l.oyun, u.id, u.ad, x.t, x.t > l.bak from public.ilan l join public.ilan_katilan x on x.ilan = l.id join public.uyeler u on u.id = x.uye
  where l.uye = auth.uid() and l.biter > now() - interval '2 days' and (select public.iki_adim()) and not public.yasakli(u.id) order by x.t desc limit 10 $$;
create or replace function public.ilan_gordum() returns void language plpgsql security definer set search_path = '' as $$
declare b uuid := public.uye_sart(); begin update public.ilan set bak = now() where uye = b and biter > now() - interval '2 days'; end $$;
-- Engelleyince karşılıklı katılımlar düşer
create or replace function public.ilan_kes() returns trigger language plpgsql security definer set search_path = '' as $$
begin delete from public.ilan_katilan x using public.ilan l where l.id = x.ilan and ((x.uye = new.uye and l.uye = new.kimi) or (x.uye = new.kimi and l.uye = new.uye)); return null; end $$;
drop trigger if exists ilan_kes on public.engel;
create trigger ilan_kes after insert on public.engel for each row execute function public.ilan_kes();

-- ---- Yıllık hedef: bu yıl kaç oyun bitireceğim. Kütüphanesi gizli üyenin hedefini yalnız kendisi görür
create or replace function public.hedef_koy(y int, adet int default null) returns void language plpgsql security definer set search_path = '' as $$
declare b uuid := public.uye_sart(); begin
  if y is null or y not between 2026 and extract(year from now())::int + 1 or coalesce(adet, 1) not between 1 and 365 then raise exception 'gecersiz'; end if;
  if adet is null then delete from public.hedef where uye = b and yil = y;
  else insert into public.hedef values (b, y, adet) on conflict (uye, yil) do update set n = excluded.n; end if; end $$;
create or replace function public.hedefler(kim uuid) returns table (yil int, n int) language sql stable security definer set search_path = '' as $$
  select h.yil, h.n from public.hedef h join public.uyeler u on u.id = h.uye where h.uye = kim and ((kim = auth.uid() and public.iki_adim())
    or (u.acik and not public.yasakli(kim) and not exists (select 1 from public.engel e where e.uye = kim and e.kimi = auth.uid()))) order by h.yil desc $$;

-- İzinler: okumak serbest, yazmak giriş ister
do $$ declare f regprocedure; begin
  for f in select p.oid::regprocedure from pg_proc p where p.pronamespace = 'public'::regnamespace and p.proname in ('odul_ver','odul_oylarim','ilan_ac','ilan_kapat','ilan_katil','ilan_bildir','ilan_bildirim','ilan_gordum','yonetim_ilan_onayla','hedef_koy') loop
    execute format('revoke all on function %s from public, anon', f); execute format('grant execute on function %s to authenticated', f); end loop;
  for f in select p.oid::regprocedure from pg_proc p where p.pronamespace = 'public'::regnamespace and p.proname in ('odul_sonuc','ilanlar','hedefler','odul_acik') loop
    execute format('revoke all on function %s from public', f); execute format('grant execute on function %s to anon, authenticated', f); end loop;
  for f in select p.oid::regprocedure from pg_proc p where p.pronamespace = 'public'::regnamespace and p.proname in ('ilan_gorunur','ilan_kes') loop
    execute format('revoke all on function %s from public, anon, authenticated', f); end loop; end $$;
notify pgrst, 'reload schema';

-- Denetim: iki sayı da 0 olmalı
select (select count(*) from pg_class where relnamespace = 'public'::regnamespace and relkind = 'r' and not relrowsecurity) as korumasiz_tablo,
  (select count(*) from pg_proc where pronamespace = 'public'::regnamespace and prosecdef and proconfig is null) as acik_islev;
