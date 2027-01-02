-- Gamerack: yönetici paneli, moderatör paneli ve destek talepleri. forum4.sql'den sonra, Supabase SQL Editor'e bütünüyle yapıştırılıp çalıştırılır.
-- Yeniden çalıştırmak zarar vermez; var olan üye, yazı, uyarı ve yasaklar kalır. Tablolara doğrudan erişim yoktur; her iş aşağıdaki denetimli işlevlerden geçer.

-- ---- Tablolar
-- Talep: kime = 'mod' ise bütün ekip, 'yon' ise yalnız yönetici görür. durum: acik (ekip yanıtlayacak), yanit (üye yanıtlayacak), kapali
create table if not exists public.talep (id bigint generated always as identity primary key, uye uuid not null references public.uyeler on delete cascade,
  kime text not null default 'mod' check (kime in ('mod','yon')), tur text not null check (tur in ('hesap','uye','icerik','hata','oneri','itiraz','ekip','diger')),
  baslik text not null check (length(baslik) between 3 and 120), durum text not null default 'acik' check (durum in ('acik','yanit','kapali')),
  acil boolean not null default false, atanan uuid references public.uyeler on delete set null, t timestamptz not null default now(), son timestamptz not null default now(), okudu timestamptz not null default now());
create index if not exists talep_son on public.talep (durum, son desc);
create index if not exists talep_uye on public.talep (uye, son desc);
-- ekip: yazan ekipten mi. ic: yalnız ekibin gördüğü not
create table if not exists public.talep_mesaj (id bigint generated always as identity primary key, talep bigint not null references public.talep on delete cascade,
  uye uuid references public.uyeler on delete set null, ekip boolean not null default false, ic boolean not null default false, metin text not null check (length(metin) between 1 and 4000), t timestamptz not null default now());
create index if not exists talep_mesaj_t on public.talep_mesaj (talep, id);
create index if not exists talep_mesaj_u on public.talep_mesaj (uye, t desc);
create table if not exists public.uye_notu (id bigint generated always as identity primary key, uye uuid not null references public.uyeler on delete cascade,
  kim uuid references public.uyeler on delete set null, metin text not null check (length(metin) between 1 and 1000), t timestamptz not null default now());
create index if not exists uye_notu_u on public.uye_notu (uye, id desc);
create table if not exists public.duyuru (id bigint generated always as identity primary key, baslik text not null check (length(baslik) between 3 and 80), metin text not null default '' check (length(metin) <= 400),
  tur text not null default 'bilgi' check (tur in ('bilgi','yenilik','onemli')), kime text not null default 'hep' check (kime in ('hep','uye')), biter timestamptz, acik boolean not null default true, t timestamptz not null default now());
create table if not exists public.hazir_yanit (id bigint generated always as identity primary key, ad text not null check (length(ad) between 2 and 60), metin text not null check (length(metin) between 1 and 2000));
-- Tek satırlık ayarlar
create table if not exists public.site_ayar (id int primary key check (id = 1), v jsonb not null default '{}');
insert into public.site_ayar (id, v) values (1, '{}') on conflict do nothing;
insert into public.hazir_yanit (ad, metin) select * from (values ('İnceliyoruz', 'Merhaba, talebini aldık. İnceleyip sana buradan döneceğiz.'), ('Daha çok bilgi gerek', 'Merhaba, yardımcı olabilmemiz için biraz daha bilgiye ihtiyacımız var. Hangi sayfada ve hangi cihazda oldu? Adım adım yazarsan hızlıca bakarız.'),
  ('Çözüldü', 'Merhaba, sorun çözüldü. Yeniden olursa bu talebe yazman yeterli.')) h(ad, metin) where not exists (select 1 from public.hazir_yanit);
alter table public.uyari add column if not exists puan smallint not null default 0 check (puan between 0 and 20);
alter table public.uyari add column if not exists biter timestamptz;
alter table public.uyari add column if not exists veren uuid references public.uyeler on delete set null;
alter table public.uyari add column if not exists geri boolean not null default false;
alter table public.yasak add column if not exists veren uuid references public.uyeler on delete set null;
-- Moderatörün izinleri: uyar, yasakla (en çok 30 gün), talep
alter table public.moderator add column if not exists izin text[] not null default array['uyar','talep'];
alter table public.gonderi add column if not exists beklet boolean not null default false;
create index if not exists gonderi_beklet on public.gonderi (id) where beklet;
create index if not exists gonderi_t on public.gonderi (t);
create index if not exists mod_kayit_kim on public.mod_kayit (kim, id desc);
create index if not exists mod_kayit_sahip on public.mod_kayit (sahip, id desc);
do $$ declare x text; begin
  foreach x in array array['talep','talep_mesaj','uye_notu','duyuru','hazir_yanit','site_ayar'] loop
    execute format('alter table public.%I enable row level security', x);
    execute format('revoke all on public.%I from anon, authenticated', x);
  end loop; end $$;

-- ---- Yetki
create or replace function public.site_ayari(k text) returns jsonb language sql stable security definer set search_path = '' as
$$ select v -> k from public.site_ayar where id = 1 $$;
create or replace function public.mod_izin(ne text) returns boolean language sql stable security definer set search_path = '' as
$$ select public.yonetici_mi() or (public.mod_mi() and exists (select 1 from public.moderator m where m.uye = auth.uid() and ne = any (m.izin))) $$;
create or replace function public.izin_sart(ne text) returns uuid language plpgsql stable security definer set search_path = '' as $$
begin if not public.mod_izin(ne) then raise exception 'yetki_yok' using errcode = '42501'; end if; return auth.uid(); end $$;
-- Yaptırım: kimse kendine, yöneticiye ya da (yönetici değilse) başka bir moderatöre uygulayamaz
create or replace function public.hedef_sart(k uuid) returns void language plpgsql stable security definer set search_path = '' as $$
begin
  if k is null or not exists (select 1 from public.uyeler where id = k) then raise exception 'uye_yok'; end if;
  if k = auth.uid() or k = public.site_uye() or exists (select 1 from public.yonetici y where y.uye = k) or (not public.yonetici_mi() and exists (select 1 from public.moderator m where m.uye = k)) then raise exception 'yetki_yok' using errcode = '42501'; end if; end $$;
-- Destek talebi yasaklı üyeye de açıktır: yasağına itiraz edebilir
create or replace function public.talep_sart() returns uuid language plpgsql stable security definer set search_path = '' as $$
declare b uuid := auth.uid(); begin
  if b is null or not exists (select 1 from public.uyeler where id = b) then raise exception 'giris_gerek' using errcode = '42501'; end if;
  if not public.iki_adim() then raise exception 'iki_adim_gerek' using errcode = '42501'; end if; return b; end $$;
-- Ekip bu talebi görebilir mi: yönetime yazılanı yalnız yönetici görür, kimse kendi talebine ekip olarak bakamaz
create or replace function public.talep_ekip(no bigint) returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.talep k where k.id = no and k.uye <> auth.uid() and (public.yonetici_mi() or (k.kime = 'mod' and public.mod_izin('talep')))) $$;
create or replace function public.ekip_mi(k uuid) returns boolean language sql stable security definer set search_path = '' as
$$ select exists (select 1 from public.yonetici where uye = k) or exists (select 1 from public.moderator where uye = k) $$;

-- ---- Destek talepleri
create or replace function public.talep_yazi(x text) returns text language plpgsql immutable set search_path = '' as $$
begin x := regexp_replace(btrim(coalesce(x, ''), E' \n\r\t'), E'\n{3,}', E'\n\n', 'g'); if x = '' or length(x) > 4000 then raise exception 'gecersiz'; end if; return x; end $$;
create or replace function public.talep_ac(alici text, konusu text, bas text, yazi text) returns bigint language plpgsql security definer set search_path = '' as $$
declare b uuid := public.talep_sart(); n bigint; y boolean := public.yasakli(b); begin
  bas := public.baslik_sart(bas); yazi := public.talep_yazi(yazi);
  if alici is null or alici not in ('mod','yon') or konusu is null or konusu not in ('hesap','uye','icerik','hata','oneri','itiraz','ekip','diger') then raise exception 'gecersiz'; end if;
  -- Moderatör şikâyeti, yasak itirazı ve ekibin kendi talebi her zaman yönetime gider
  if konusu in ('ekip','itiraz') or y or public.ekip_mi(b) then alici := 'yon'; end if;
  if y then konusu := 'itiraz'; end if;
  perform pg_advisory_xact_lock(hashtextextended(b::text, 21));
  if (select count(*) from public.talep where uye = b and durum <> 'kapali') >= (case when y then 1 else 3 end) then raise exception 'talep_cok'; end if;
  if (select count(*) from public.talep where uye = b and t > now() - interval '1 day') >= 5 then raise exception 'cok_hizli'; end if;
  delete from public.talep where durum = 'kapali' and son < now() - interval '180 days';
  insert into public.talep (uye, kime, tur, baslik) values (b, alici, konusu, bas) returning id into n;
  insert into public.talep_mesaj (talep, uye, metin) values (n, b, yazi); return n; end $$;
create or replace function public.taleplerim() returns json language plpgsql stable security definer set search_path = '' as $$
declare b uuid := public.talep_sart(); begin return json_build_object(
  'l', (select coalesce(json_agg(json_build_object('id', k.id, 'kime', k.kime, 'tur', k.tur, 'baslik', k.baslik, 'durum', k.durum, 't', k.t, 'son', k.son,
      'yeni', exists (select 1 from public.talep_mesaj m where m.talep = k.id and m.ekip and not m.ic and m.t > k.okudu)) order by (k.durum = 'kapali'), k.son desc), '[]')
    from (select * from public.talep where uye = b order by (durum = 'kapali'), son desc limit 50) k),
  'uyari', (select coalesce(json_agg(json_build_object('id', w.id, 'metin', w.metin, 'puan', w.puan, 't', w.t, 'biter', w.biter, 'bitti', w.biter is not null and w.biter <= now()) order by w.id desc), '[]') from (select * from public.uyari where uye = b and not geri order by id desc limit 30) w)); end $$;
-- Hem üye hem ekip okur; iç notları yalnız ekip görür
create or replace function public.talep_oku(no bigint) returns json language plpgsql security definer set search_path = '' as $$
declare b uuid := public.talep_sart(); k public.talep; e boolean; begin
  select * into k from public.talep where id = no; e := k.id is not null and public.talep_ekip(no);
  if k.id is null or (k.uye <> b and not e) then raise exception 'talep_yok'; end if;
  if k.uye = b then update public.talep set okudu = now() where id = no; end if;
  return json_build_object('id', k.id, 'kime', k.kime, 'tur', k.tur, 'baslik', k.baslik, 'durum', k.durum, 't', k.t, 'son', k.son, 'ekip', e, 'uye', k.uye, 'ad', (select ad from public.uyeler where id = k.uye),
    'acil', case when e then k.acil end, 'atanan', case when e then (select json_build_object('id', u.id, 'ad', u.ad) from public.uyeler u where u.id = k.atanan) end,
    'yasakli', case when e then public.yasakli(k.uye) end, 'uyari', case when e then (select count(*) from public.uyari w where w.uye = k.uye and not w.geri) end,
    'diger', case when e then (select count(*) from public.talep d where d.uye = k.uye and d.id <> no and (d.kime = 'mod' or public.yonetici_mi())) end,
    'kadro', case when e then (select json_agg(json_build_object('id', u.id, 'ad', u.ad) order by u.ad) from public.uyeler u where exists (select 1 from public.yonetici y where y.uye = u.id) or k.kime = 'mod' and exists (select 1 from public.moderator m where m.uye = u.id and 'talep' = any (m.izin))) end,
    'm', (select json_agg(json_build_object('id', m.id, 'uye', m.uye, 'ad', u.ad, 'ekip', m.ekip, 'ic', m.ic, 'metin', m.metin, 't', m.t) order by m.id) from public.talep_mesaj m left join public.uyeler u on u.id = m.uye where m.talep = no and (e or not m.ic))); end $$;
create or replace function public.talep_yaz(no bigint, yazi text, gizli boolean default false) returns void language plpgsql security definer set search_path = '' as $$
declare b uuid := public.talep_sart(); k public.talep; e boolean; begin
  yazi := public.talep_yazi(yazi); select * into k from public.talep where id = no for update; e := k.id is not null and public.talep_ekip(no);
  if k.id is null or (k.uye <> b and not e) then raise exception 'talep_yok'; end if;
  gizli := coalesce(gizli, false); if gizli and not e then raise exception 'yetki_yok'; end if;
  -- Kapanan talep iki hafta içinde yazılınca yeniden açılır
  if not e and k.durum = 'kapali' and k.son < now() - interval '14 days' then raise exception 'talep_kapali'; end if;
  perform pg_advisory_xact_lock(hashtextextended(b::text, 21));
  if not e and ((select count(*) from public.talep_mesaj where uye = b and t > now() - interval '10 minutes') >= 8 or (select count(*) from public.talep_mesaj where talep = no and not ekip) >= 200)
    or exists (select 1 from public.talep_mesaj where talep = no and uye = b and metin = yazi and t > now() - interval '10 minutes') then raise exception 'cok_hizli'; end if;
  insert into public.talep_mesaj (talep, uye, ekip, ic, metin) values (no, b, e, gizli, yazi);
  if not gizli then update public.talep set durum = case when e then 'yanit' else 'acik' end, son = now(), okudu = case when e then okudu else now() end, atanan = case when e then coalesce(atanan, b) else atanan end where id = no; end if; end $$;
-- Üye yalnız kapatabilir; ekip durumu, aciliyeti, sorumluyu ve kime gittiğini değiştirir
create or replace function public.talep_duzen(no bigint, ne text, deger text default null) returns void language plpgsql security definer set search_path = '' as $$
declare b uuid := public.talep_sart(); k public.talep; e boolean; a uuid; begin
  select * into k from public.talep where id = no for update; e := k.id is not null and public.talep_ekip(no);
  if k.id is null or (k.uye <> b and not e) then raise exception 'talep_yok'; end if;
  if ne = 'kapat' then update public.talep set durum = 'kapali', son = now() where id = no and durum <> 'kapali'; 
  elsif not e then raise exception 'yetki_yok' using errcode = '42501';
  elsif ne = 'ac' then update public.talep set durum = 'acik', son = now() where id = no;
  elsif ne = 'acil' then update public.talep set acil = (deger = '1') where id = no;
  elsif ne = 'kime' and deger in ('mod','yon') then
    if deger = 'mod' and public.ekip_mi(k.uye) then raise exception 'gecersiz'; end if;
    update public.talep set kime = deger, atanan = case when deger = 'yon' and not exists (select 1 from public.yonetici y where y.uye = atanan) then null else atanan end where id = no;
  elsif ne = 'ata' then a := nullif(deger, '')::uuid;
    if a is not null and not (exists (select 1 from public.yonetici where uye = a) or k.kime = 'mod' and exists (select 1 from public.moderator where uye = a and 'talep' = any (izin))) then raise exception 'gecersiz'; end if;
    update public.talep set atanan = a where id = no;
  else raise exception 'gecersiz'; end if;
  if e then perform public.mod_yaz('talep_' || ne, null, k.uye, '#' || no || ' ' || k.baslik); end if; end $$;
create or replace function public.talep_liste(suz text default 'acik', ara text default '', atla int default 0) returns json language plpgsql stable security definer set search_path = '' as $$
declare b uuid := public.izin_sart('talep'); y boolean := public.yonetici_mi(); a text := lower(btrim(coalesce(ara, ''))); begin return (
  with g as (select k.*, u.ad from public.talep k join public.uyeler u on u.id = k.uye where k.uye <> b and (y or k.kime = 'mod')),
    s as (select * from g where (case suz when 'acik' then durum = 'acik' when 'bana' then durum <> 'kapali' and atanan = b when 'yanit' then durum = 'yanit' when 'kapali' then durum = 'kapali' when 'yon' then durum <> 'kapali' and kime = 'yon' else true end)
      and (a = '' or strpos(lower(baslik), a) > 0 or strpos(public.ad_kok(ad), public.ad_kok(a)) > 0 or ltrim(a, '#') = id::text))
  select json_build_object('n', json_build_object('acik', count(*) filter (where durum = 'acik'), 'bana', count(*) filter (where durum <> 'kapali' and atanan = b), 'yanit', count(*) filter (where durum = 'yanit'), 'kapali', count(*) filter (where durum = 'kapali'), 'yon', count(*) filter (where durum <> 'kapali' and kime = 'yon')),
    'say', (select count(*) from s),
    'l', (select coalesce(json_agg(json_build_object('id', q.id, 'uye', q.uye, 'ad', q.ad, 'kime', q.kime, 'tur', q.tur, 'baslik', q.baslik, 'durum', q.durum, 'acil', q.acil, 't', q.t, 'son', q.son, 'atanan', (select u.ad from public.uyeler u where u.id = q.atanan),
        'ozet', (select left(m.metin, 160) from public.talep_mesaj m where m.talep = q.id and not m.ic order by m.id desc limit 1)) order by q.s1, q.s2, q.s3), '[]')
      from (select s.*, (durum = 'kapali') as s1, (not acil) as s2, case when durum = 'acik' then extract(epoch from son) else -extract(epoch from son) end as s3 from s order by s1, s2, s3 offset greatest(atla, 0) limit 30) q)) from g); end $$;

-- ---- Bildirilenler: altı tür içerik tek kuyrukta
create or replace function public.panel_kuyruk() returns table (tur text, id bigint, uye uuid, ad text, yer text, konu bigint, metin text, t timestamptz, sayi bigint, nedenler text[])
language sql stable security definer set search_path = '' as $$
  select q.tur, q.id, q.uye, u.ad, q.yer, q.konu, q.metin, q.t, q.n, q.ne from (
    select 'forum' as tur, g.id, g.uye, coalesce(k.baslik, g.baslik) as yer, coalesce(g.ust, g.id) as konu, g.metin, g.t, s.n, s.ne from (select gonderi as i, count(*) n, array_agg(neden) filter (where neden <> '') ne from public.sikayet group by 1) s join public.gonderi g on g.id = s.i and not g.onayli left join public.gonderi k on k.id = g.ust
    union all select 'duvar', d.id, d.uye, (select w.ad from public.uyeler w where w.id = d.sahip), null, d.metin, d.t, s.n, s.ne from (select duvar as i, count(*) n, array_agg(neden) filter (where neden <> '') ne from public.duvar_sikayet group by 1) s join public.duvar d on d.id = s.i and not d.onayli
    union all select 'liste', l.id, l.uye, l.baslik, null, l.aciklama, l.g, s.n, s.ne from (select liste as i, count(*) n, array_agg(neden) filter (where neden <> '') ne from public.liste_sikayet group by 1) s join public.liste l on l.id = s.i and not l.onayli
    union all select 'gunluk', g.id, g.uye, g.ad, null, g.yazi, g.t, s.n, s.ne from (select gunluk as i, count(*) n, array_agg(neden) filter (where neden <> '') ne from public.gunluk_sikayet group by 1) s join public.gunluk g on g.id = s.i and g.paylas and not g.onayli
    union all select 'ilan', l.id, l.uye, l.oyun, null, l.mesaj, l.t, s.n, s.ne from (select ilan as i, count(*) n, array_agg(neden) filter (where neden <> '') ne from public.ilan_sikayet group by 1) s join public.ilan l on l.id = s.i and not l.onayli and l.biter > now()
    union all select 'ipucu', i.id, i.uye, i.oyun_ad, null, i.yazi, i.t, s.n, s.ne from (select ipucu as i, count(*) n, array_agg(neden) filter (where neden <> '') ne from public.ipucu_sikayet group by 1) s join public.ipucu i on i.id = s.i and not i.onayli) q
  join public.uyeler u on u.id = q.uye $$;
create or replace function public.panel_sikayet() returns json language plpgsql stable security definer set search_path = '' as $$
begin perform public.mod_sart(); return json_build_object(
  'l', (select coalesce(json_agg(row_to_json(q) order by q.sayi desc, q.t desc), '[]') from (select * from public.panel_kuyruk() order by sayi desc, t desc limit 100) q),
  'bekleyen', (select coalesce(json_agg(json_build_object('id', g.id, 'uye', g.uye, 'ad', u.ad, 'konu', coalesce(g.ust, g.id), 'yer', coalesce(k.baslik, g.baslik), 'yeni', g.ust is null, 'metin', g.metin, 't', g.t) order by g.id), '[]')
    from (select * from public.gonderi where beklet order by id limit 100) g join public.uyeler u on u.id = g.uye left join public.gonderi k on k.id = g.ust)); end $$;
-- ne: uygun (bildirimleri siler, yazı kalır) ya da sil
create or replace function public.panel_isle(tur text, no bigint, ne text) returns void language plpgsql security definer set search_path = '' as $$
declare s uuid; m text; k bigint; begin
  perform public.mod_sart(); if ne not in ('uygun','sil') or ne is null then raise exception 'gecersiz'; end if;
  if tur = 'forum' then select g.uye, coalesce(g.baslik || ': ', '') || g.metin, coalesce(g.ust, g.id) into s, m, k from public.gonderi g where g.id = no for update;
  elsif tur = 'duvar' then select d.uye, d.metin into s, m from public.duvar d where d.id = no for update;
  elsif tur = 'liste' then select l.uye, l.baslik into s, m from public.liste l where l.id = no for update;
  elsif tur = 'gunluk' then select g.uye, g.ad || ': ' || g.yazi into s, m from public.gunluk g where g.id = no and g.paylas for update;
  elsif tur = 'ilan' then select l.uye, l.oyun || ': ' || l.mesaj into s, m from public.ilan l where l.id = no for update;
  elsif tur = 'ipucu' then select i.uye, i.oyun_ad || ': ' || i.yazi into s, m from public.ipucu i where i.id = no for update;
  else raise exception 'gecersiz'; end if;
  if s is null then raise exception 'gonderi_yok'; end if;
  if ne = 'sil' then
    if not public.mod_dokunur(s) then raise exception 'yetki_yok' using errcode = '42501'; end if;
    if tur = 'forum' then perform public.gonderi_sil(no); return; elsif tur = 'duvar' then delete from public.duvar where id = no; elsif tur = 'liste' then delete from public.liste where id = no;
    elsif tur = 'gunluk' then delete from public.gunluk where id = no; elsif tur = 'ilan' then delete from public.ilan where id = no; else delete from public.ipucu where id = no; end if;
    perform public.mod_yaz(tur || '_sil', null, s, m);
  else
    if tur = 'forum' then update public.gonderi set onayli = true where id = no; delete from public.sikayet where gonderi = no;
    elsif tur = 'duvar' then update public.duvar set onayli = true where id = no; delete from public.duvar_sikayet where duvar = no;
    elsif tur = 'liste' then update public.liste set onayli = true where id = no; delete from public.liste_sikayet where liste = no;
    elsif tur = 'gunluk' then update public.gunluk set onayli = true where id = no; delete from public.gunluk_sikayet where gunluk = no;
    elsif tur = 'ilan' then update public.ilan set onayli = true where id = no; delete from public.ilan_sikayet where ilan = no;
    else update public.ipucu set onayli = true where id = no; delete from public.ipucu_sikayet where ipucu = no; end if;
    perform public.mod_yaz('bildirim_uygun', k, s, m);
  end if; end $$;

-- ---- Onay kuyruğu, kelime süzgeci ve forumu geçici kapatma: hepsi ayarlardan açılır, başta kapalıdır
create or replace function public.suz(x text) returns text language plpgsql stable security definer set search_path = '' as $$
declare d text; begin if x is null then return null; end if;
  select '\m(' || string_agg(case when k like '%*' then left(k, -1) || '\w*' else k || '\M' end, '|') || ')' into d from jsonb_array_elements_text(coalesce(public.site_ayari('kelime'), '[]')) k;
  return case when d is null then x else regexp_replace(x, d, '***', 'gi') end; end $$;
create or replace function public.gonderi_onu() returns trigger language plpgsql security definer set search_path = '' as $$
declare a jsonb; begin
  new.metin := public.suz(new.metin); new.baslik := public.suz(new.baslik);
  if tg_op = 'UPDATE' and new.metin is not distinct from old.metin then return new; end if;
  select v into a from public.site_ayar where id = 1;
  if coalesce((a ->> 'onay')::boolean, false) and not new.beklet and new.uye <> public.site_uye() and not public.ekip_mi(new.uye)
    and (not coalesce((a ->> 'onay_bag')::boolean, true) or new.metin ~* '(https?://|www\.)')
    and (select count(*) from (select 1 from public.gonderi g where g.uye = new.uye and not g.beklet and g.id is distinct from new.id limit 51) q) < coalesce((a ->> 'onay_n')::int, 3) then new.beklet := true; end if;
  return new; end $$;
drop trigger if exists gonderi_onu on public.gonderi;
create trigger gonderi_onu before insert or update of metin, baslik on public.gonderi for each row execute function public.gonderi_onu();
create or replace function public.duvar_onu() returns trigger language plpgsql security definer set search_path = '' as $$
begin new.metin := public.suz(new.metin); return new; end $$;
drop trigger if exists duvar_onu on public.duvar;
create trigger duvar_onu before insert or update of metin on public.duvar for each row execute function public.duvar_onu();
create or replace function public.gonderi_gorunur(no bigint) returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.gonderi g where g.id = no and not public.yasakli(g.uye)
    and not exists (select 1 from public.engel e where e.uye = auth.uid() and e.kimi = g.uye)
    and (not g.beklet or g.uye = auth.uid() or public.mod_mi())
    and (g.onayli or g.uye = auth.uid() or (select count(*) from public.sikayet s where s.gonderi = g.id) < 3 or public.mod_mi())) $$;
create or replace function public.yazi_hizi(b uuid, yazi text, kok bigint) returns void language plpgsql security definer set search_path = '' as $$
begin
  if coalesce((public.site_ayari('kapali'))::boolean, false) and not public.mod_mi() then raise exception 'forum_kapali'; end if;
  perform pg_advisory_xact_lock(hashtextextended(b::text, 8));
  if (select count(*) from public.gonderi where uye = b and t > now() - interval '1 minute') >= 4
    or (select count(*) from public.gonderi where uye = b and t > now() - interval '1 day') >= 100
    or (kok is null and (select count(*) from public.gonderi where uye = b and ust is null and t > now() - interval '1 hour') >= 5)
    or exists (select 1 from public.gonderi where uye = b and metin = yazi and ust is not distinct from kok and t > now() - interval '10 minutes')
    then raise exception 'cok_hizli'; end if; end $$;
create or replace function public.gonderi_bekliyor(no bigint) returns boolean language sql stable security definer set search_path = '' as
$$ select exists (select 1 from public.gonderi where id = no and uye = auth.uid() and beklet) $$;
create or replace function public.panel_onay(no bigint, ne text) returns void language plpgsql security definer set search_path = '' as $$
declare g public.gonderi; begin
  perform public.mod_sart(); select * into g from public.gonderi where id = no and beklet for update; if g.id is null then raise exception 'gonderi_yok'; end if;
  if ne = 'onayla' then update public.gonderi set beklet = false where id = no; update public.gonderi set son = now() where id = coalesce(g.ust, g.id); perform public.mod_yaz('onayla', coalesce(g.ust, g.id), g.uye, coalesce(g.baslik || ': ', '') || g.metin);
  elsif ne = 'sil' then perform public.gonderi_sil(no); else raise exception 'gecersiz'; end if; end $$;

-- ---- Uyarı ve yasak
create or replace function public.uyari_puani(k uuid) returns int language sql stable security definer set search_path = '' as
$$ select coalesce(sum(puan), 0)::int from public.uyari where uye = k and not geri and (biter is null or biter > now()) $$;
create or replace function public.panel_uyar(kim uuid, yazi text, kac int default 0, gun int default null) returns json language plpgsql security definer set search_path = '' as $$
declare b uuid := public.izin_sart('uyar'); p int; e jsonb; oto int; begin
  perform public.hedef_sart(kim); yazi := btrim(coalesce(yazi, ''), E' \n\r\t');
  if length(yazi) not between 3 and 500 or coalesce(kac, 0) not between 0 and 20 or gun not between 1 and 365 then raise exception 'gecersiz'; end if;
  if not public.yonetici_mi() and (select count(*) from public.uyari where veren = b and t > now() - interval '1 day') >= 40 then raise exception 'cok_hizli'; end if;
  insert into public.uyari (uye, metin, puan, biter, veren) values (kim, yazi, coalesce(kac, 0), now() + make_interval(days => gun), b);
  perform public.mod_yaz('uyar', null, kim, case when coalesce(kac, 0) > 0 then kac || ' puan: ' else '' end || yazi); p := public.uyari_puani(kim);
  -- Kendiliğinden yasak: ayarlarda açıksa, toplam puanın geçtiği en yüksek basamak uygulanır
  if coalesce((public.site_ayari('esik'))::boolean, false) and coalesce(kac, 0) > 0 and not public.yasakli(kim) then
    select (x ->> 'gun')::int into oto from jsonb_array_elements(coalesce(public.site_ayari('basamak'), '[]')) x where (x ->> 'puan')::int <= p order by (x ->> 'puan')::int desc limit 1;
    if oto is not null then insert into public.yasak (uye, neden, bitis, veren) values (kim, left('Uyarı puanın ' || p || ' oldu. Son uyarı: ' || yazi, 300), now() + make_interval(days => oto), null)
      on conflict (uye) do update set neden = excluded.neden, bitis = excluded.bitis, veren = null, t = now(); perform public.mod_yaz('oto_yasak', null, kim, oto || ' gün'); end if; end if;
  return json_build_object('puan', p, 'yasak', oto); end $$;
create or replace function public.panel_uyari_geri(no bigint) returns void language plpgsql security definer set search_path = '' as $$
declare b uuid := public.izin_sart('uyar'); w public.uyari; begin
  select * into w from public.uyari where id = no for update; if w.id is null then return; end if;
  if w.veren is distinct from b and not public.yonetici_mi() then raise exception 'yetki_yok' using errcode = '42501'; end if;
  update public.uyari set geri = true, goruldu = true where id = no; perform public.mod_yaz('uyari_geri', null, w.uye, w.metin); end $$;
create or replace function public.panel_yasakla(kim uuid, sebep text, gun int default null) returns void language plpgsql security definer set search_path = '' as $$
declare b uuid := public.izin_sart('yasakla'); y public.yasak; begin
  perform public.hedef_sart(kim); sebep := btrim(coalesce(sebep, ''));
  if length(sebep) > 300 or gun not between 1 and 3650 then raise exception 'gecersiz'; end if;
  select * into y from public.yasak where uye = kim and (bitis is null or bitis > now());
  if not public.yonetici_mi() and (gun is null or gun > 30 or sebep = '') then raise exception 'sure_uzun'; end if;
  -- Moderatör, yöneticinin koyduğu daha uzun yasağı kısaltamaz
  if not public.yonetici_mi() and y.uye is not null and y.veren is distinct from b then raise exception 'yetki_yok' using errcode = '42501'; end if;
  insert into public.yasak (uye, neden, bitis, veren) values (kim, sebep, now() + make_interval(days => gun), b)
    on conflict (uye) do update set neden = excluded.neden, bitis = excluded.bitis, veren = excluded.veren, t = now();
  perform public.mod_yaz('yasakla', null, kim, case when gun is null then 'Süresiz' else gun || ' gün' end || case when sebep <> '' then ': ' || sebep else '' end); end $$;
create or replace function public.panel_yasak_kaldir(kim uuid) returns void language plpgsql security definer set search_path = '' as $$
declare b uuid := public.izin_sart('yasakla'); y public.yasak; begin
  select * into y from public.yasak where uye = kim for update; if y.uye is null then return; end if;
  if y.veren is distinct from b and not public.yonetici_mi() then raise exception 'yetki_yok' using errcode = '42501'; end if;
  delete from public.yasak where uye = kim; perform public.mod_yaz('yasak_kaldir', null, kim, y.neden); end $$;
-- Eski pencereden yapılan işlemler de kayda geçer
create or replace function public.yonetim_uyar(kim uuid, yazi text) returns void language plpgsql security definer set search_path = '' as $$
begin perform public.yonetici_sart(); perform public.panel_uyar(kim, yazi, 0, null); end $$;
create or replace function public.yonetim_yasakla(kim uuid, sebep text, gun int default null) returns void language plpgsql security definer set search_path = '' as $$
begin perform public.yonetici_sart(); if exists (select 1 from public.yonetici where uye = kim) then raise exception 'yonetici_yasaklanamaz'; end if; perform public.panel_yasakla(kim, sebep, gun); end $$;
create or replace function public.yonetim_yasak_kaldir(kim uuid) returns void language plpgsql security definer set search_path = '' as $$
begin perform public.yonetici_sart(); perform public.panel_yasak_kaldir(kim); end $$;
create or replace function public.panel_yaptirim() returns json language plpgsql stable security definer set search_path = '' as $$
declare b uuid := public.mod_sart(); y boolean := public.yonetici_mi(); begin return json_build_object(
  'yasak', (select coalesce(json_agg(json_build_object('uye', q.uye, 'ad', u.ad, 'neden', q.neden, 'bitis', q.bitis, 't', q.t, 'veren', v.ad, 'kaldir', public.mod_izin('yasakla') and (y or q.veren = b)) order by q.t desc), '[]')
    from (select * from public.yasak where bitis is null or bitis > now() order by t desc limit 200) q join public.uyeler u on u.id = q.uye left join public.uyeler v on v.id = q.veren),
  'uyari', (select coalesce(json_agg(json_build_object('id', w.id, 'uye', w.uye, 'ad', u.ad, 'metin', w.metin, 'puan', w.puan, 't', w.t, 'biter', w.biter, 'geri', w.geri, 'goruldu', w.goruldu, 'veren', v.ad, 'al', not w.geri and public.mod_izin('uyar') and (y or w.veren = b)) order by w.id desc), '[]')
    from (select * from public.uyari order by id desc limit 100) w join public.uyeler u on u.id = w.uye left join public.uyeler v on v.id = w.veren)); end $$;

-- ---- Üyeler: moderatör e-posta görmez
create or replace function public.panel_ara(ara text) returns json language plpgsql stable security definer set search_path = '' as $$
begin perform public.mod_sart(); return (select coalesce(json_agg(json_build_object('id', q.id, 'ad', q.ad, 'olus', q.olus, 'yazi', (select count(*) from public.gonderi g where g.uye = q.id), 'puan', public.uyari_puani(q.id), 'yasakli', public.yasakli(q.id), 'ekip', public.ekip_mi(q.id)) order by q.s, q.olus desc), '[]')
  from (select u.id, u.ad, u.olus, (public.ad_kok(u.ad) <> public.ad_kok(ara)) as s from public.uyeler u where u.id <> public.site_uye() and strpos(public.ad_kok(u.ad), public.ad_kok(coalesce(ara, ''))) > 0 order by s, u.olus desc limit 40) q); end $$;
create or replace function public.panel_uye(kim uuid) returns json language plpgsql stable security definer set search_path = '' as $$
declare b uuid := public.mod_sart(); y boolean := public.yonetici_mi(); h boolean; begin
  h := kim <> b and kim <> public.site_uye() and not exists (select 1 from public.yonetici z where z.uye = kim) and (y or not exists (select 1 from public.moderator m where m.uye = kim));
  return (select json_build_object('id', u.id, 'ad', u.ad, 'olus', u.olus, 'acik', u.acik, 'eposta', case when y then a.email end, 'son', case when y then a.last_sign_in_at end,
    'yonetici', exists (select 1 from public.yonetici z where z.uye = u.id), 'mod', exists (select 1 from public.moderator m where m.uye = u.id), 'izin', (select m.izin from public.moderator m where m.uye = u.id),
    'uyar', h and public.mod_izin('uyar'), 'yasakla', h and public.mod_izin('yasakla'), 'yon', y,
    'foto', exists (select 1 from public.resim r where r.uye = u.id), 'imza', (select i.metin from public.imza i where i.uye = u.id), 'puan', public.uyari_puani(u.id),
    'say', json_build_object('konu', (select count(*) from public.gonderi where uye = u.id and ust is null), 'yanit', (select count(*) from public.gonderi where uye = u.id and ust is not null), 'duvar', (select count(*) from public.duvar where uye = u.id), 'oyun', (select count(*) from public.kutuphane where uye = u.id),
      'silinen', (select count(*) from public.mod_kayit k where k.sahip = u.id and k.islem in ('sil','duvar_sil','liste_sil','gunluk_sil','ilan_sil','ipucu_sil')), 'talep', (select count(*) from public.talep k where k.uye = u.id and (y or k.kime = 'mod'))),
    'yasak', (select json_build_object('neden', q.neden, 'bitis', q.bitis, 't', q.t, 'veren', (select v.ad from public.uyeler v where v.id = q.veren), 'kaldir', public.mod_izin('yasakla') and (y or q.veren = b)) from public.yasak q where q.uye = u.id and (q.bitis is null or q.bitis > now())),
    'uyari', (select coalesce(json_agg(json_build_object('id', w.id, 'metin', w.metin, 'puan', w.puan, 't', w.t, 'biter', w.biter, 'geri', w.geri, 'goruldu', w.goruldu, 'veren', (select v.ad from public.uyeler v where v.id = w.veren), 'al', not w.geri and public.mod_izin('uyar') and (y or w.veren = b)) order by w.id desc), '[]') from (select * from public.uyari where uye = u.id order by id desc limit 30) w),
    'not', (select coalesce(json_agg(json_build_object('id', n.id, 'metin', n.metin, 't', n.t, 'kim', (select v.ad from public.uyeler v where v.id = n.kim), 'sil', y or n.kim = b) order by n.id desc), '[]') from (select * from public.uye_notu where uye = u.id order by id desc limit 50) n),
    'rozet', (select coalesce(json_agg(json_build_object('id', r.id, 'ad', r.ad, 'renk', r.renk) order by r.id), '[]') from public.uye_rozet r where r.uye = u.id),
    'yazi', (select coalesce(json_agg(json_build_object('id', g.id, 'konu', coalesce(g.ust, g.id), 'baslik', coalesce(g.baslik, (select k.baslik from public.gonderi k where k.id = g.ust)), 'metin', left(g.metin, 200), 't', g.t) order by g.id desc), '[]') from (select * from public.gonderi where uye = u.id order by id desc limit 8) g),
    'kayit', (select coalesce(json_agg(json_build_object('kim', v.ad, 'islem', k.islem, 'ozet', k.ozet, 't', k.t) order by k.id desc), '[]') from (select * from public.mod_kayit where sahip = u.id order by id desc limit 15) k left join public.uyeler v on v.id = k.kim))
  from public.uyeler u join auth.users a on a.id = u.id where u.id = kim); end $$;
create or replace function public.panel_not(kim uuid, yazi text) returns void language plpgsql security definer set search_path = '' as $$
declare b uuid := public.mod_sart(); begin
  if panel_not.kim = b and not public.yonetici_mi() or not exists (select 1 from public.uyeler where id = panel_not.kim) then raise exception 'yetki_yok' using errcode = '42501'; end if;
  yazi := btrim(coalesce(yazi, ''), E' \n\r\t'); if length(yazi) not between 1 and 1000 or (select count(*) from public.uye_notu n where n.uye = panel_not.kim) >= 200 then raise exception 'gecersiz'; end if;
  insert into public.uye_notu (uye, kim, metin) values (panel_not.kim, b, yazi); end $$;
create or replace function public.panel_not_sil(no bigint) returns void language plpgsql security definer set search_path = '' as $$
declare b uuid := public.mod_sart(); begin delete from public.uye_notu n where n.id = no and (n.kim = b or public.yonetici_mi()); end $$;
-- Spam temizliği: üyenin forum, duvar, ilan, ipucu, liste ve paylaştığı günlük yazılarını siler, hesabı süresiz yasaklar
create or replace function public.panel_temizle(kim uuid) returns int language plpgsql security definer set search_path = '' as $$
declare n int := 0; k int; begin perform public.yonetici_sart(); perform public.hedef_sart(kim);
  delete from public.gonderi where uye = kim and ust is not null; get diagnostics k = row_count; n := n + k; delete from public.gonderi where uye = kim; get diagnostics k = row_count; n := n + k;
  delete from public.duvar where uye = kim; get diagnostics k = row_count; n := n + k; delete from public.ilan where uye = kim; get diagnostics k = row_count; n := n + k;
  delete from public.ipucu where uye = kim; get diagnostics k = row_count; n := n + k; delete from public.liste where uye = kim; get diagnostics k = row_count; n := n + k;
  delete from public.gunluk where uye = kim and paylas; get diagnostics k = row_count; n := n + k;
  perform public.panel_yasakla(kim, 'Spam', null); perform public.mod_yaz('temizle', null, kim, n || ' yazı'); return n; end $$;

-- ---- Ekip, kayıt, duyuru, hazır yanıt, ayar
create or replace function public.moderator_yap(kim uuid, durum boolean) returns void language plpgsql security definer set search_path = '' as $$
begin perform public.yonetici_sart();
  if coalesce(durum, false) then
    if kim = public.site_uye() or public.yasakli(kim) or exists (select 1 from public.yonetici y where y.uye = kim) then raise exception 'gecersiz'; end if;
    insert into public.moderator (uye) values (kim) on conflict do nothing;
  else delete from public.moderator where uye = kim; update public.talep set atanan = null where atanan = kim; end if;
  perform public.mod_yaz(case when durum then 'mod_ekle' else 'mod_cikar' end, null, kim, ''); end $$;
create or replace function public.panel_izin(kim uuid, izinler text[]) returns void language plpgsql security definer set search_path = '' as $$
begin perform public.yonetici_sart(); if izinler is null or not izinler <@ array['uyar','yasakla','talep'] then raise exception 'gecersiz'; end if;
  update public.moderator set izin = izinler where uye = kim; if not found then raise exception 'uye_yok'; end if;
  if not 'talep' = any (izinler) then update public.talep set atanan = null where atanan = kim; end if;
  perform public.mod_yaz('izin', null, kim, array_to_string(izinler, ', ')); end $$;
create or replace function public.panel_ekip() returns json language plpgsql stable security definer set search_path = '' as $$
begin perform public.mod_sart(); return (select coalesce(json_agg(json_build_object('id', u.id, 'ad', u.ad, 'yonetici', q.y, 'izin', q.izin, 't', q.t, 'gorev', (select count(*) from public.mod_kayit k where k.kim = u.id and k.t > now() - interval '30 days'),
    'talep', (select count(distinct m.talep) from public.talep_mesaj m where m.uye = u.id and m.ekip and m.t > now() - interval '30 days')) order by q.y desc, q.t), '[]')
  from (select uye, true as y, null::text[] as izin, null::timestamptz as t from public.yonetici union all select m.uye, false, m.izin, m.t from public.moderator m where not exists (select 1 from public.yonetici z where z.uye = m.uye)) q join public.uyeler u on u.id = q.uye); end $$;
create or replace function public.panel_kayit(kisi uuid default null, grup text default '', once bigint default null) returns json language plpgsql stable security definer set search_path = '' as $$
begin perform public.mod_sart(); return (select coalesce(json_agg(json_build_object('id', k.id, 'kim', a.ad, 'kimId', k.kim, 'islem', k.islem, 'konu', (select coalesce(g.ust, g.id) from public.gonderi g where g.id = k.konu), 'sahip', s.ad, 'sahipId', k.sahip, 'ozet', k.ozet, 't', k.t) order by k.id desc), '[]')
  from (select * from public.mod_kayit z where (kisi is null or z.kim = kisi) and (once is null or z.id < once)
      and (public.yonetici_mi() or z.islem not like 'talep\_%' or exists (select 1 from public.talep t where z.ozet like '#' || t.id || ' %' and t.kime = 'mod'))
      and case grup when 'uye' then z.islem in ('uyar','uyari_geri','yasakla','yasak_kaldir','oto_yasak','temizle') when 'talep' then z.islem like 'talep\_%' when 'ekip' then z.islem in ('mod_ekle','mod_cikar','izin','ayar','duyuru')
        when 'icerik' then z.islem not like 'talep\_%' and z.islem not in ('uyar','uyari_geri','yasakla','yasak_kaldir','oto_yasak','temizle','mod_ekle','mod_cikar','izin','ayar','duyuru') else true end
    order by z.id desc limit 50) k left join public.uyeler a on a.id = k.kim left join public.uyeler s on s.id = k.sahip); end $$;
create or replace function public.duyurular() returns json language sql stable security definer set search_path = '' as $$
  select coalesce(json_agg(json_build_object('id', d.id, 'baslik', d.baslik, 'metin', d.metin, 'tur', d.tur, 'kime', d.kime) order by (d.tur = 'onemli') desc, d.id desc), '[]')
  from (select * from public.duyuru where acik and (biter is null or biter > now()) and (kime = 'hep' or auth.uid() is not null) order by id desc limit 3) d $$;
create or replace function public.panel_duyuru(no bigint, bas text, yazi text, turu text, alici text, gun int, acik boolean) returns bigint language plpgsql security definer set search_path = '' as $$
declare n bigint; begin perform public.yonetici_sart(); bas := btrim(coalesce(bas, '')); yazi := btrim(coalesce(yazi, ''));
  if no is null then insert into public.duyuru (baslik, metin, tur, kime, biter, acik) values (bas, yazi, turu, alici, now() + make_interval(days => gun), coalesce(panel_duyuru.acik, true)) returning id into n;
  else update public.duyuru d set baslik = bas, metin = yazi, tur = turu, kime = alici, biter = now() + make_interval(days => gun), acik = coalesce(panel_duyuru.acik, true) where d.id = no returning d.id into n; end if;
  perform public.mod_yaz('duyuru', null, null, bas); return n; end $$;
create or replace function public.panel_duyuru_sil(no bigint) returns void language plpgsql security definer set search_path = '' as $$
begin perform public.yonetici_sart(); delete from public.duyuru where id = no; end $$;
create or replace function public.panel_hazir() returns json language plpgsql stable security definer set search_path = '' as $$
begin perform public.izin_sart('talep'); return (select coalesce(json_agg(json_build_object('id', h.id, 'ad', h.ad, 'metin', h.metin) order by h.ad), '[]') from public.hazir_yanit h); end $$;
create or replace function public.panel_hazir_yaz(no bigint, adi text, yazi text) returns void language plpgsql security definer set search_path = '' as $$
begin perform public.yonetici_sart(); adi := btrim(coalesce(adi, '')); yazi := btrim(coalesce(yazi, ''), E' \n\r\t');
  if no is not null and yazi = '' then delete from public.hazir_yanit where id = no;
  elsif no is not null then update public.hazir_yanit set ad = adi, metin = yazi where id = no;
  else if (select count(*) from public.hazir_yanit) >= 50 then raise exception 'gecersiz'; end if; insert into public.hazir_yanit (ad, metin) values (adi, yazi); end if; end $$;
create or replace function public.panel_ayar(yeni jsonb default null) returns json language plpgsql security definer set search_path = '' as $$
declare k text; n int := 0; b jsonb; begin perform public.yonetici_sart();
  if yeni is not null then
    if jsonb_typeof(yeni) <> 'object' or exists (select 1 from jsonb_object_keys(yeni) x where x not in ('kapali','onay','onay_bag','onay_n','kelime','esik','basamak')) then raise exception 'gecersiz'; end if;
    foreach k in array array['kapali','onay','onay_bag','esik'] loop if yeni ? k and jsonb_typeof(yeni -> k) <> 'boolean' then raise exception 'gecersiz'; end if; end loop;
    if yeni ? 'onay_n' and (jsonb_typeof(yeni -> 'onay_n') <> 'number' or (yeni ->> 'onay_n')::numeric not between 1 and 50 or (yeni ->> 'onay_n')::numeric % 1 <> 0) then raise exception 'gecersiz'; end if;
    if yeni ? 'kelime' then
      if jsonb_typeof(yeni -> 'kelime') <> 'array' or jsonb_array_length(yeni -> 'kelime') > 300 then raise exception 'gecersiz'; end if;
      for k in select jsonb_array_elements_text(yeni -> 'kelime') loop if k is null or k !~ '^[[:alnum:]çğıöşüÇĞİÖŞÜ]{2,30}\*?$' then raise exception 'kelime_gecersiz'; end if; end loop; end if;
    if yeni ? 'basamak' then
      if jsonb_typeof(yeni -> 'basamak') <> 'array' or jsonb_array_length(yeni -> 'basamak') > 5 then raise exception 'gecersiz'; end if;
      for b in select jsonb_array_elements(yeni -> 'basamak') loop if coalesce(b ->> 'puan', '') !~ '^\d{1,2}$' or coalesce(b ->> 'gun', '') !~ '^\d{1,3}$' or (b ->> 'puan')::int < 1 or (b ->> 'gun')::int < 1 then raise exception 'gecersiz'; end if; end loop; end if;
    update public.site_ayar set v = v || yeni where id = 1;
    perform public.mod_yaz('ayar', null, null, (select string_agg(x, ', ') from jsonb_object_keys(yeni) x)); end if;
  return (select v::json from public.site_ayar where id = 1); end $$;

-- ---- Özetler
create or replace function public.panel_ozet() returns json language plpgsql stable security definer set search_path = '' as $$
declare b uuid := public.mod_sart(); y boolean := public.yonetici_mi(); tl boolean := public.mod_izin('talep'); begin return json_build_object(
  'yon', y, 'izin', json_build_object('uyar', public.mod_izin('uyar'), 'yasakla', public.mod_izin('yasakla'), 'talep', tl),
  'bildirim', (select count(*) from public.panel_kuyruk()), 'onay', (select count(*) from public.gonderi where beklet),
  'talep', case when tl then (select count(*) from public.talep k where k.durum = 'acik' and k.uye <> b and (y or k.kime = 'mod')) else 0 end,
  'bana', case when tl then (select count(*) from public.talep k where k.durum <> 'kapali' and k.atanan = b) else 0 end,
  'yasak', (select count(*) from public.yasak where bitis is null or bitis > now()), 'uyari', (select count(*) from public.uyari where t > now() - interval '30 days' and not geri),
  'yazi', (select count(*) from public.gonderi where t > now() - interval '1 day'), 'kapali', coalesce((public.site_ayari('kapali'))::boolean, false)); end $$;
create or replace function public.panel_istatistik(gun int default 30) returns json language plpgsql stable security definer set search_path = '' as $$
declare b date; begin perform public.yonetici_sart(); gun := case when gun in (7, 30, 90) then gun else 30 end; b := (now() at time zone 'Europe/Istanbul')::date - gun + 1; return json_build_object(
  'uye', (select count(*) from public.uyeler where id <> public.site_uye()), 'aktif', (select count(*) from public.varlik where t > now() - interval '24 hours'), 'simdi', (select count(*) from public.varlik where t > now() - interval '5 minutes'),
  'konu', (select count(*) from public.gonderi where ust is null), 'yanit', (select count(*) from public.gonderi where ust is not null), 'yorum', (select count(*) from public.yorum), 'oyun', (select count(*) from public.kutuphane), 'liste', (select count(*) from public.liste),
  'boy', pg_database_size(current_database()), 'gunler', (select json_agg(json_build_object('g', d.g::date, 'uye', coalesce(u.n, 0), 'yazi', coalesce(y.n, 0), 'talep', coalesce(k.n, 0)) order by d.g)
    from generate_series(b::timestamp, (b + gun - 1)::timestamp, interval '1 day') d(g)
    left join (select (olus at time zone 'Europe/Istanbul')::date g, count(*) n from public.uyeler where olus > b - 1 and id <> public.site_uye() group by 1) u on u.g = d.g::date
    left join (select (t at time zone 'Europe/Istanbul')::date g, count(*) n from public.gonderi where t > b - 1 and uye <> public.site_uye() group by 1) y on y.g = d.g::date
    left join (select (t at time zone 'Europe/Istanbul')::date g, count(*) n from public.talep where t > b - 1 group by 1) k on k.g = d.g::date),
  'yeni', (select json_agg(json_build_object('id', q.id, 'ad', q.ad, 't', q.olus) order by q.olus desc) from (select * from public.uyeler where id <> public.site_uye() order by olus desc limit 6) q),
  'duyuru', (select coalesce(json_agg(json_build_object('id', d.id, 'baslik', d.baslik, 'metin', d.metin, 'tur', d.tur, 'kime', d.kime, 'biter', d.biter, 'acik', d.acik, 't', d.t) order by d.id desc), '[]') from (select * from public.duyuru order by id desc limit 50) d)); end $$;

-- Girişte ve 40 saniyede bir sorulan durum: üyeye gelen destek yanıtı ve ekibin bekleyen işi de eklendi
create or replace function public.benim_durum() returns json language sql stable security definer set search_path = '' as $$
  select json_build_object(
    'yasak', (select json_build_object('neden', neden, 'bitis', bitis) from public.yasak where uye = auth.uid() and (bitis is null or bitis > now())),
    'uyari', (select coalesce(json_agg(json_build_object('id', id, 'metin', metin, 't', t, 'puan', puan) order by id), '[]') from public.uyari where uye = auth.uid() and not goruldu and not geri),
    'okunmamis', (select count(*) from public.mesaj m where kime = auth.uid() and not okundu and not public.yasakli(m.kimden)
      and not exists (select 1 from public.engel e where e.uye = auth.uid() and e.kimi = m.kimden))
      + (select count(*) from public.grup_uye w join public.grup_mesaj m on m.grup = w.grup and m.id > w.okunan and m.uye <> w.uye where w.uye = auth.uid() and not w.cikti and not public.yasakli(m.uye) and not exists (select 1 from public.engel e where e.uye = w.uye and e.kimi = m.uye)),
    'mod', public.mod_mi(), 'duvar', (select duvar from public.uyeler where id = auth.uid()),
    'talep', (select coalesce(json_agg(json_build_object('id', k.id, 'baslik', k.baslik, 't', k.son)), '[]') from public.talep k where k.uye = auth.uid() and k.son > k.okudu and exists (select 1 from public.talep_mesaj m where m.talep = k.id and m.ekip and not m.ic and m.t > k.okudu)),
    'is', case when public.mod_mi() then (select json_build_object('bildirim', o -> 'bildirim', 'onay', o -> 'onay', 'talep', o -> 'talep') from public.panel_ozet() o) end,
    'mesaj', (select mesaj from public.uyeler where id = auth.uid())) where public.iki_adim() $$;

-- ---- İzinler: duyurular herkese açık, gerisi giriş ister; iç işlevler dışarıya kapalı
do $$ declare f regprocedure; begin
  for f in select p.oid::regprocedure from pg_proc p where p.pronamespace = 'public'::regnamespace and p.proname in ('talep_ac','taleplerim','talep_oku','talep_yaz','talep_duzen','talep_liste','panel_sikayet','panel_isle','gonderi_bekliyor','panel_onay','panel_uyar','panel_uyari_geri','panel_yasakla','panel_yasak_kaldir','panel_yaptirim',
    'panel_ara','panel_uye','panel_not','panel_not_sil','panel_temizle','moderator_yap','panel_izin','panel_ekip','panel_kayit','panel_duyuru','panel_duyuru_sil','panel_hazir','panel_hazir_yaz','panel_ayar','panel_ozet','panel_istatistik','benim_durum','yonetim_uyar','yonetim_yasakla','yonetim_yasak_kaldir') loop
    execute format('revoke all on function %s from public, anon', f); execute format('grant execute on function %s to authenticated', f); end loop;
  for f in select p.oid::regprocedure from pg_proc p where p.pronamespace = 'public'::regnamespace and p.proname in ('site_ayari','mod_izin','izin_sart','hedef_sart','talep_sart','talep_ekip','ekip_mi','talep_yazi','panel_kuyruk','suz','gonderi_onu','duvar_onu','uyari_puani','yazi_hizi','gonderi_gorunur') loop
    execute format('revoke all on function %s from public, anon, authenticated', f); end loop;
  grant execute on function public.duyurular() to anon, authenticated; end $$;
notify pgrst, 'reload schema';

-- Denetim: durum sütununda PANEL KURULDU yazmalı, iki sayı da 0 olmalı
select case when to_regprocedure('public.panel_ozet()') is not null and to_regprocedure('public.talep_ac(text,text,text,text)') is not null and exists (select 1 from public.site_ayar) then 'PANEL KURULDU' else 'EKSIK' end as durum,
  (select count(*) from pg_class where relnamespace = 'public'::regnamespace and relkind = 'r' and not relrowsecurity) as korumasiz_tablo,
  (select count(*) from pg_proc where pronamespace = 'public'::regnamespace and prosecdef and proconfig is null) as acik_islev;
