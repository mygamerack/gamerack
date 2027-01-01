-- Gamerack: arkadaş akışı ve üye takibi. liste.sql'den sonra, Supabase SQL Editor'e bütünüyle yapıştırılıp çalıştırılır. Yeniden çalıştırmak zarar vermez; var olan takipler ve hareketler kalır.
-- Tablolara doğrudan erişim yoktur; her iş aşağıdaki denetimli işlevlerden geçer.
create table if not exists public.izle (
  uye uuid not null references public.uyeler on delete cascade,
  kimi uuid not null references public.uyeler on delete cascade,
  t timestamptz not null default now(), primary key (uye, kimi), check (uye <> kimi));
create index if not exists izle_kimi on public.izle (kimi, t desc);
create table if not exists public.izle_bakis (uye uuid primary key references public.uyeler on delete cascade, t timestamptz not null default now());
-- Satırı olan üyenin hareketleri akışta gösterilmez ve kaydedilmez
create table if not exists public.akis_gizli (uye uuid primary key references public.uyeler on delete cascade);
-- Yalnız kütüphane hareketleri: oyuna başlama, bitirme ve toplu ekleme (oyun boş, n sayı). Konu, yorum ve listeler kendi tablolarından okunur
create table if not exists public.hareket (
  id bigint generated always as identity primary key,
  uye uuid not null references public.uyeler on delete cascade,
  tur text not null check (tur in ('bitti','basladi','toplu')),
  oyun text, n int, t timestamptz not null default now(),
  check ((tur = 'toplu') = (oyun is null)),
  foreign key (uye, oyun) references public.kutuphane (uye, oyun) on delete cascade);
create unique index if not exists hareket_oyun on public.hareket (uye, oyun) where oyun is not null;
create unique index if not exists hareket_toplu on public.hareket (uye) where oyun is null;
create index if not exists hareket_t on public.hareket (t desc);
do $$ declare x text; begin
  foreach x in array array['izle','izle_bakis','akis_gizli','hareket'] loop
    execute format('alter table public.%I enable row level security', x);
    execute format('revoke all on public.%I from anon, authenticated', x);
  end loop; end $$;

create or replace function public.hareket_turu(v jsonb) returns text language sql immutable set search_path = '' as
$$ select case when v ->> 'st' in ('0','6') then 'bitti' when v ->> 'st' in ('1','7') then 'basladi' end $$;

-- Bir seferde beşten çok oyun eklenirse (Steam'den aktarma, ilk giriş) tek satır olur. Akıştaki bir sorun kütüphaneye kaydetmeyi asla durdurmaz
create or replace function public.hareket_ekle() returns trigger language plpgsql security definer set search_path = '' as $$
declare r record; begin
  begin
    for r in select y.uye, count(*)::int as n from yeni y where not exists (select 1 from public.akis_gizli g where g.uye = y.uye) group by y.uye loop
      if r.n > 5 then
        insert into public.hareket (uye, tur, n) values (r.uye, 'toplu', r.n)
          on conflict (uye) where oyun is null do update set n = excluded.n + case when public.hareket.t > now() - interval '1 hour' then public.hareket.n else 0 end, t = now();
      else
        insert into public.hareket (uye, tur, oyun) select y.uye, public.hareket_turu(y.v), y.oyun from yeni y where y.uye = r.uye and public.hareket_turu(y.v) is not null
          on conflict (uye, oyun) where oyun is not null do update set tur = excluded.tur, t = now();
      end if;
    end loop;
  exception when others then raise warning 'hareket: %', sqlerrm; end;
  return null; end $$;
create or replace function public.hareket_degis() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  begin
    delete from public.hareket h using yeni y where h.uye = y.uye and h.oyun = y.oyun and h.tur is distinct from public.hareket_turu(y.v);
    if (select count(*) from yeni) <= 5 then
      insert into public.hareket (uye, tur, oyun) select y.uye, public.hareket_turu(y.v), y.oyun from yeni y join eski e on e.uye = y.uye and e.oyun = y.oyun
        where public.hareket_turu(y.v) is not null and public.hareket_turu(y.v) is distinct from public.hareket_turu(e.v)
          and not exists (select 1 from public.akis_gizli g where g.uye = y.uye)
        on conflict (uye, oyun) where oyun is not null do update set tur = excluded.tur, t = now();
    end if;
  exception when others then raise warning 'hareket: %', sqlerrm; end;
  return null; end $$;
-- Toplu ekleme geri alınırsa sayısı da düşer
create or replace function public.hareket_azalt() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  begin
    update public.hareket h set n = h.n - s.n from (select uye, count(*)::int as n from eski group by uye having count(*) > 5) s where h.uye = s.uye and h.oyun is null and h.t > now() - interval '1 hour';
    delete from public.hareket h using (select distinct uye from eski) s where h.uye = s.uye and h.oyun is null and h.n <= 5;
  exception when others then raise warning 'hareket: %', sqlerrm; end;
  return null; end $$;
drop trigger if exists hareket_ekle on public.kutuphane;
create trigger hareket_ekle after insert on public.kutuphane referencing new table as yeni for each statement execute function public.hareket_ekle();
drop trigger if exists hareket_degis on public.kutuphane;
create trigger hareket_degis after update on public.kutuphane referencing old table as eski new table as yeni for each statement execute function public.hareket_degis();
drop trigger if exists hareket_azalt on public.kutuphane;
create trigger hareket_azalt after delete on public.kutuphane referencing old table as eski for each statement execute function public.hareket_azalt();

-- Engelleyince iki yöndeki takip de biter
create or replace function public.izle_kes() returns trigger language plpgsql security definer set search_path = '' as $$
begin delete from public.izle where (uye = new.uye and kimi = new.kimi) or (uye = new.kimi and kimi = new.uye); return null; end $$;
drop trigger if exists izle_kes on public.engel;
create trigger izle_kes after insert on public.engel for each row execute function public.izle_kes();

-- Bakan kişi bu üyeyi akışta görebilir mi: yasaklı değil, akışı kapalı değil, iki yönde de engel yok
create or replace function public.akis_gorunur(kim uuid) returns boolean language sql stable security definer set search_path = '' as $$
  select not public.yasakli(kim) and not exists (select 1 from public.akis_gizli g where g.uye = kim)
    and not exists (select 1 from public.engel e where (e.uye = auth.uid() and e.kimi = kim) or (e.uye = kim and e.kimi = auth.uid())) $$;

-- hepsi: bütün üyeler; değilse yalnız takip edilenler. Gizli kütüphanenin hareketi hiç verilmez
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
      order by l.t desc, 'l' || l.id desc limit 30))
  select a.no, a.tur, a.uye, u.ad, a.t, a.oyun, a.oyun_ad, a.puan, a.adet, a.baslik, a.metin from a join kisi u on u.id = a.uye order by a.t desc, a.no desc limit 30 $$;

create or replace function public.uye_izle(kim uuid, durum boolean) returns void language plpgsql security definer set search_path = '' as $$
declare b uuid := public.uye_sart(); begin
  if kim is null or durum is null then raise exception 'gecersiz'; end if;
  if not durum then delete from public.izle where uye = b and kimi = kim; return; end if;
  if kim = b or not exists (select 1 from public.uyeler where id = kim) or public.yasakli(kim)
    or exists (select 1 from public.engel e where e.uye = kim and e.kimi = b) then raise exception 'izle_yok'; end if;
  if exists (select 1 from public.engel e where e.uye = b and e.kimi = kim) then raise exception 'sen_engelledin'; end if;
  perform pg_advisory_xact_lock(hashtextextended(b::text, 10));
  if (select count(*) from public.izle where uye = b) >= 500 or (select count(*) from public.izle where uye = b and t > now() - interval '1 hour') >= 60 then raise exception 'cok_hizli'; end if;
  insert into public.izle (uye, kimi) values (b, kim) on conflict do nothing; end $$;
-- Kimi takip ettiğini yalnız üyenin kendisi, kendisini kimin takip ettiğini de yalnız takip edilen görür
create or replace function public.izlediklerim() returns table (id uuid, ad text) language sql stable security definer set search_path = '' as $$
  select u.id, u.ad from public.izle i join public.uyeler u on u.id = i.kimi where i.uye = auth.uid() and (select public.iki_adim()) and not public.yasakli(u.id) order by i.t desc $$;
create or replace function public.izleyenlerim() returns table (id uuid, ad text, t timestamptz, yeni boolean, adet bigint) language sql stable security definer set search_path = '' as $$
  select u.id, u.ad, i.t, i.t > coalesce((select b.t from public.izle_bakis b where b.uye = auth.uid()), '-infinity'), count(*) over ()
  from public.izle i join public.uyeler u on u.id = i.uye where i.kimi = auth.uid() and (select public.iki_adim()) and not public.yasakli(u.id) order by i.t desc limit 50 $$;
create or replace function public.izle_gordum() returns void language plpgsql security definer set search_path = '' as $$
declare b uuid := public.uye_sart(); begin insert into public.izle_bakis values (b, now()) on conflict (uye) do update set t = now(); end $$;
-- Hareketlerim akışta görünsün mü. durum boşsa yalnız şu anki ayarı söyler; kapatınca tutulan hareketler silinir
create or replace function public.akis_ayar(durum boolean default null) returns boolean language plpgsql security definer set search_path = '' as $$
declare b uuid := public.uye_sart(); begin
  if durum then delete from public.akis_gizli where uye = b;
  elsif not durum then insert into public.akis_gizli values (b) on conflict do nothing; delete from public.hareket where uye = b; end if;
  return not exists (select 1 from public.akis_gizli where uye = b); end $$;

-- İzinler: herkesin akışını okumak serbest, gerisi giriş ister
do $$ declare f regprocedure; begin
  for f in select p.oid::regprocedure from pg_proc p where p.pronamespace = 'public'::regnamespace and p.proname in ('uye_izle','izlediklerim','izleyenlerim','izle_gordum','akis_ayar') loop
    execute format('revoke all on function %s from public, anon', f); execute format('grant execute on function %s to authenticated', f); end loop;
  for f in select p.oid::regprocedure from pg_proc p where p.pronamespace = 'public'::regnamespace and p.proname in ('hareket_turu','hareket_ekle','hareket_degis','hareket_azalt','izle_kes','akis_gorunur') loop
    execute format('revoke all on function %s from public, anon, authenticated', f); end loop; end $$;
revoke all on function public.arkadas_akis(boolean, timestamptz, text) from public; grant execute on function public.arkadas_akis(boolean, timestamptz, text) to anon, authenticated;
notify pgrst, 'reload schema';

-- Denetim: iki sayı da 0 olmalı
select (select count(*) from pg_class where relnamespace = 'public'::regnamespace and relkind = 'r' and not relrowsecurity) as korumasiz_tablo,
  (select count(*) from pg_proc where pronamespace = 'public'::regnamespace and prosecdef and proconfig is null) as acik_islev;
