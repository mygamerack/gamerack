-- Gamerack güvenlik sıkılaştırması. Supabase SQL Editor'e bütünüyle yapıştırılıp çalıştırılır.
-- Yeniden çalıştırmak zarar vermez; üyelere ve kayıtlara dokunmaz.

-- 1) İki adımlı giriş: kodu kurmuş bir hesaba yalnız şifreyle girilirse hiçbir hesap verisi açılmaz
create or replace function public.iki_adim() returns boolean language sql stable security definer set search_path = '' as $$
  select coalesce(auth.jwt() ->> 'aal', 'aal1') = 'aal2'
    or not exists (select 1 from auth.mfa_factors where user_id = auth.uid() and status::text = 'verified') $$;
revoke all on function public.iki_adim() from public, anon;
grant execute on function public.iki_adim() to authenticated;
do $$ declare x text; begin
  foreach x in array array['uyeler','kutuphane','notlar','takip','yorum'] loop
    execute format('drop policy if exists iki_adim on public.%I', x);
    execute format('create policy iki_adim on public.%I as restrictive for all to authenticated
      using ((select public.iki_adim())) with check ((select public.iki_adim()))', x);
  end loop; end $$;

create or replace function public.yonetici_mi() returns boolean language sql stable security definer set search_path = '' as
$$ select public.iki_adim() and exists (select 1 from public.yonetici where uye = auth.uid()) $$;
create or replace function public.uye_sart() returns uuid language plpgsql stable security definer set search_path = '' as $$
declare b uuid := auth.uid(); begin
  if b is null or not exists (select 1 from public.uyeler where id = b) then raise exception 'giris_gerek' using errcode = '42501'; end if;
  if not public.iki_adim() then raise exception 'iki_adim_gerek' using errcode = '42501'; end if;
  if public.yasakli(b) then raise exception 'yasakli' using errcode = '42501'; end if;
  return b; end $$;
create or replace function public.hesabimi_sil() returns void language plpgsql security definer set search_path = '' as $$
begin
  if not public.iki_adim() then raise exception 'iki_adim_gerek' using errcode = '42501'; end if;
  delete from auth.users where id = auth.uid();
end $$;
create or replace function public.uyari_okudum(no bigint) returns void language sql security definer set search_path = '' as
$$ update public.uyari set goruldu = true where id = no and uye = auth.uid() and public.iki_adim() $$;
create or replace function public.benim_durum() returns json language sql stable security definer set search_path = '' as $$
  select json_build_object(
    'yasak', (select json_build_object('neden', neden, 'bitis', bitis) from public.yasak where uye = auth.uid() and (bitis is null or bitis > now())),
    'uyari', (select coalesce(json_agg(json_build_object('id', id, 'metin', metin, 't', t) order by id), '[]') from public.uyari where uye = auth.uid() and not goruldu),
    'okunmamis', (select count(*) from public.mesaj m where kime = auth.uid() and not okundu and not public.yasakli(m.kimden)
      and not exists (select 1 from public.engel e where e.uye = auth.uid() and e.kimi = m.kimden)),
    'mesaj', (select mesaj from public.uyeler where id = auth.uid())) where public.iki_adim() $$;
create or replace function public.sohbetler() returns table (id uuid, ad text, metin text, t timestamptz, benden boolean, okunmamis bigint, engel boolean)
language sql stable security definer set search_path = '' as $$
  select s.k, u.ad, left(s.metin, 90), s.t, s.kimden = auth.uid(),
    (select count(*) from public.mesaj o where o.kime = auth.uid() and o.kimden = s.k and not o.okundu),
    exists (select 1 from public.engel e where e.uye = auth.uid() and e.kimi = s.k)
  from (select distinct on (q.k) q.* from (select case when m.kimden = auth.uid() then m.kime else m.kimden end k, m.* from public.mesaj m
      where auth.uid() in (m.kimden, m.kime)) q order by q.k, q.id desc) s
  join public.uyeler u on u.id = s.k where not public.yasakli(s.k) and (select public.iki_adim()) order by s.id desc limit 100 $$;

-- 2) Yönetici ya da site gibi görünen adlar alınamaz; üye olduktan sonra ad değiştirilemez
create or replace function public.ad_yasak(t text) returns boolean language sql immutable set search_path = '' as $$
  select bool_or(k ~ '(gamerack|yonetic|yonetim|administrat|moderat)'
    or k ~ '^(the)?(admin|mod|destek|support|sistem|system|resmi|official|root|kurucu|owner|founder|staff|ekip|team)(ekibi|team|user|hesap|hesabi)?$')
  from unnest(array[translate(public.ad_kok(t), 'çğöşü0134578_269', 'cgosuoieastb'), translate(public.ad_kok(t), 'çğöşü0123456789_', 'cgosu')]) k $$;
create or replace function public.ad_denet() returns trigger language plpgsql set search_path = '' as $$
begin if public.ad_yasak(new.ad) then raise exception 'ad_yasak' using errcode = '23514'; end if; return new; end $$;
drop trigger if exists ad_denet on public.uyeler;
create trigger ad_denet before insert or update of ad on public.uyeler for each row execute function public.ad_denet();
create or replace function public.ad_bos(t text) returns boolean language sql stable security definer set search_path = '' as
$$ select not public.ad_yasak(t) and not exists (select 1 from public.uyeler where public.ad_kok(ad) = public.ad_kok(t)) $$;
revoke all on function public.ad_yasak(text), public.ad_denet() from public, anon, authenticated;
revoke update on public.uyeler from anon, authenticated;
grant update (acik) on public.uyeler to authenticated;

-- 3) Yoruma ileri tarih yazılıp listenin başında tutulamaz
create or replace function public.yorum_zaman() returns trigger language plpgsql set search_path = '' as $$
begin new.t := greatest(0, least(new.t, (extract(epoch from now()) * 1000)::bigint)); return new; end $$;
drop trigger if exists yorum_zaman on public.yorum;
create trigger yorum_zaman before insert or update on public.yorum for each row execute function public.yorum_zaman();
revoke all on function public.yorum_zaman() from public, anon, authenticated;

-- 4) Profil resmi yalnız gerçek JPEG başlığıyla kabul edilir
alter table public.resim drop constraint if exists resim_jpeg;
alter table public.resim add constraint resim_jpeg check (veri like 'data:image/jpeg;base64,/9j/%') not valid;

-- 5) İleride eklenecek tablo ve işlevler kendiliğinden dışarıya açılmaz
alter default privileges in schema public revoke all on tables from anon, authenticated;
alter default privileges in schema public revoke all on sequences from anon, authenticated;
alter default privileges in schema public revoke all on functions from anon, authenticated;
revoke create on schema public from public, anon, authenticated;
notify pgrst, 'reload schema';

-- Denetim: iki sayı da 0 olmalı (korumasız tablo, arama yolu sabitlenmemiş yetkili işlev)
select (select count(*) from pg_class where relnamespace = 'public'::regnamespace and relkind = 'r' and not relrowsecurity) as korumasiz_tablo,
  (select count(*) from pg_proc where pronamespace = 'public'::regnamespace and prosecdef and proconfig is null) as acik_islev;
