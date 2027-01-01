-- Gamerack: forumun üçüncü bölümü (moderatörler, düzenleme geçmişi, konu birleştirme ve ayırma, toplu işlem, gelişmiş arama, inceleme puanı, haftanın konuları, profil duvarı, grup mesajı). profil.sql'den sonra, Supabase SQL Editor'e bütünüyle yapıştırılıp çalıştırılır.
-- Yeniden çalıştırmak zarar vermez; var olan konu, yanıt, mesaj ve üyeler kalır. Tablolara doğrudan erişim yoktur; her iş aşağıdaki denetimli işlevlerden geçer.

create table if not exists public.moderator (uye uuid primary key references public.uyeler on delete cascade, t timestamptz not null default now());
-- Moderasyon kaydı: kim, ne yaptı. Yazının sahibi hesabını silerse kaydı da silinir; kayıtlar 180 gün durur
create table if not exists public.mod_kayit (id bigint generated always as identity primary key, kim uuid references public.uyeler on delete cascade, islem text not null, konu bigint, sahip uuid references public.uyeler on delete cascade, ozet text not null default '' check (length(ozet) <= 200), t timestamptz not null default now());
create index if not exists mod_kayit_t on public.mod_kayit (t desc);
create table if not exists public.gonderi_eski (id bigint generated always as identity primary key, gonderi bigint not null references public.gonderi on delete cascade, baslik text, metin text not null, t timestamptz not null default now());
create index if not exists gonderi_eski_g on public.gonderi_eski (gonderi, id desc);
alter table public.gonderi add column if not exists puan smallint check (puan between 1 and 10), add column if not exists arti text[] check (cardinality(arti) <= 5), add column if not exists eksi text[] check (cardinality(eksi) <= 5);
alter table public.uyeler add column if not exists duvar boolean not null default true;
create table if not exists public.duvar (id bigint generated always as identity primary key, sahip uuid not null references public.uyeler on delete cascade, uye uuid not null references public.uyeler on delete cascade, ust bigint references public.duvar on delete cascade, metin text not null check (length(metin) between 1 and 500), onayli boolean not null default false, t timestamptz not null default now());
create index if not exists duvar_sahip on public.duvar (sahip, id desc) where ust is null;
create index if not exists duvar_ust on public.duvar (ust, id) where ust is not null;
create index if not exists duvar_uye on public.duvar (uye, t desc);
create table if not exists public.duvar_sikayet (duvar bigint not null references public.duvar on delete cascade, uye uuid not null references public.uyeler on delete cascade, neden text not null default '' check (length(neden) <= 300), t timestamptz not null default now(), primary key (duvar, uye));
create table if not exists public.grup (id bigint generated always as identity primary key, ad text not null check (length(ad) between 2 and 40), kuran uuid references public.uyeler on delete set null, t timestamptz not null default now());
-- cikti: ayrılan üye yeniden eklenemez. okunan: gördüğü son mesaj. bas: katıldığı andaki son mesaj, öncesini göremez
create table if not exists public.grup_uye (grup bigint not null references public.grup on delete cascade, uye uuid not null references public.uyeler on delete cascade, bas bigint not null default 0, okunan bigint not null default 0, cikti boolean not null default false, t timestamptz not null default now(), primary key (grup, uye));
create index if not exists grup_uye_uye on public.grup_uye (uye);
create table if not exists public.grup_mesaj (id bigint generated always as identity primary key, grup bigint not null references public.grup on delete cascade, uye uuid not null references public.uyeler on delete cascade, metin text not null check (length(metin) between 1 and 1000), t timestamptz not null default now());
create index if not exists grup_mesaj_g on public.grup_mesaj (grup, id desc);
create index if not exists grup_mesaj_u on public.grup_mesaj (uye, t desc);
do $$ declare x text; begin
  foreach x in array array['moderator','mod_kayit','gonderi_eski','duvar','duvar_sikayet','grup','grup_uye','grup_mesaj'] loop
    execute format('alter table public.%I enable row level security', x);
    execute format('revoke all on public.%I from anon, authenticated', x);
  end loop; end $$;

-- Moderatör: yönetici ya da yöneticinin seçtiği üye. Forumu ve duvar yazılarını düzenler; üye yasaklayamaz, e-posta göremez
create or replace function public.mod_mi() returns boolean language sql stable security definer set search_path = '' as
$$ select public.yonetici_mi() or (public.iki_adim() and exists (select 1 from public.moderator where uye = auth.uid()) and not public.yasakli(auth.uid())) $$;
create or replace function public.mod_sart() returns uuid language plpgsql stable security definer set search_path = '' as $$
begin if not public.mod_mi() then raise exception 'yetki_yok' using errcode = '42501'; end if; return auth.uid(); end $$;
-- Moderatör, yöneticinin yazısına dokunamaz
create or replace function public.mod_dokunur(k uuid) returns boolean language sql stable security definer set search_path = '' as
$$ select public.yonetici_mi() or (public.mod_mi() and not exists (select 1 from public.yonetici y where y.uye = k)) $$;
create or replace function public.mod_yaz(ne text, k bigint, s uuid, o text) returns void language plpgsql security definer set search_path = '' as $$
begin insert into public.mod_kayit (kim, islem, konu, sahip, ozet) values (auth.uid(), ne, k, s, left(coalesce(o, ''), 200)); delete from public.mod_kayit where t < now() - interval '180 days'; end $$;
create or replace function public.moderator_yap(kim uuid, durum boolean) returns void language plpgsql security definer set search_path = '' as $$
begin perform public.yonetici_sart();
  if coalesce(durum, false) then
    if public.yasakli(kim) or exists (select 1 from public.yonetici y where y.uye = kim) then raise exception 'gecersiz'; end if;
    insert into public.moderator (uye) values (kim) on conflict do nothing; else delete from public.moderator where uye = kim; end if;
  perform public.mod_yaz(case when durum then 'mod_ekle' else 'mod_cikar' end, null, kim, ''); end $$;
create or replace function public.mod_ozet() returns json language plpgsql stable security definer set search_path = '' as $$
begin perform public.mod_sart(); return json_build_object(
  'modlar', (select coalesce(json_agg(json_build_object('id', u.id, 'ad', u.ad, 't', m.t) order by m.t), '[]') from public.moderator m join public.uyeler u on u.id = m.uye),
  'kayit', (select coalesce(json_agg(json_build_object('id', k.id, 'kim', a.ad, 'islem', k.islem, 'konu', (select coalesce(g.ust, g.id) from public.gonderi g where g.id = k.konu), 'sahip', s.ad, 'ozet', k.ozet, 't', k.t) order by k.id desc), '[]')
    from (select * from public.mod_kayit order by id desc limit 60) k left join public.uyeler a on a.id = k.kim left join public.uyeler s on s.id = k.sahip),
  'duvar', (select coalesce(json_agg(json_build_object('id', d.id, 'ad', u.ad, 'uye', d.uye, 'sahip', w.ad, 'metin', d.metin, 't', d.t, 'sayi', q.n, 'nedenler', q.ne) order by q.n desc, d.id desc), '[]')
    from (select duvar, count(*) as n, array_agg(neden) filter (where neden <> '') as ne from public.duvar_sikayet group by duvar) q join public.duvar d on d.id = q.duvar and not d.onayli join public.uyeler u on u.id = d.uye join public.uyeler w on w.id = d.sahip)); end $$;

-- Var olan işlevler moderatörü de tanır; adların yanında Moderatör rozeti çıkar
create or replace function public.gonderi_gorunur(no bigint) returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.gonderi g where g.id = no and not public.yasakli(g.uye)
    and not exists (select 1 from public.engel e where e.uye = auth.uid() and e.kimi = g.uye)
    and (g.onayli or g.uye = auth.uid() or (select count(*) from public.sikayet s where s.gonderi = g.id) < 3 or public.mod_mi())) $$;
create or replace function public.uye_ek(kimler uuid[]) returns table (id uuid, foto text, yonetici boolean, rozet json)
language sql stable security definer set search_path = '' as $$
  select u.id, r.veri, exists (select 1 from public.yonetici y where y.uye = u.id),
    (select coalesce(json_agg(json_build_object('ad', z.ad, 'renk', z.renk) order by z.id), '[]') from (select 0 as id, 'Moderatör' as ad, 'yesil' as renk from public.moderator m where m.uye = u.id union all select r2.id, r2.ad, r2.renk from public.uye_rozet r2 where r2.uye = u.id) z)
  from public.uyeler u left join public.resim r on r.uye = u.id
  where u.id = any (kimler[1:60]) and (not public.yasakli(u.id) or public.yonetici_mi()) $$;
create or replace function public.benim_durum() returns json language sql stable security definer set search_path = '' as $$
  select json_build_object(
    'yasak', (select json_build_object('neden', neden, 'bitis', bitis) from public.yasak where uye = auth.uid() and (bitis is null or bitis > now())),
    'uyari', (select coalesce(json_agg(json_build_object('id', id, 'metin', metin, 't', t) order by id), '[]') from public.uyari where uye = auth.uid() and not goruldu),
    'okunmamis', (select count(*) from public.mesaj m where kime = auth.uid() and not okundu and not public.yasakli(m.kimden)
      and not exists (select 1 from public.engel e where e.uye = auth.uid() and e.kimi = m.kimden))
      + (select count(*) from public.grup_uye w join public.grup_mesaj m on m.grup = w.grup and m.id > w.okunan and m.uye <> w.uye where w.uye = auth.uid() and not w.cikti and not public.yasakli(m.uye) and not exists (select 1 from public.engel e where e.uye = w.uye and e.kimi = m.uye)),
    'mod', public.mod_mi(), 'duvar', (select duvar from public.uyeler where id = auth.uid()),
    'mesaj', (select mesaj from public.uyeler where id = auth.uid())) where public.iki_adim() $$;
create or replace function public.konu_yaz(kok bigint, yazi text, alinan bigint default null) returns bigint language plpgsql security definer set search_path = '' as $$
declare b uuid := public.uye_sart(); n bigint; k public.gonderi; begin
  yazi := public.yazi_sart(yazi);
  select * into k from public.gonderi where id = kok and ust is null for update;
  if k.id is null or not public.gonderi_gorunur(kok) or exists (select 1 from public.engel e where e.uye = k.uye and e.kimi = b) then raise exception 'gonderi_yok'; end if;
  if k.kilitli and not public.mod_mi() then raise exception 'konu_kilitli'; end if;
  perform public.yazi_hizi(b, yazi, kok);
  if not exists (select 1 from public.gonderi a where a.id = alinan and (a.id = kok or a.ust = kok) and public.gonderi_gorunur(a.id)) then alinan := null; end if;
  insert into public.gonderi (uye, ust, metin, alinti) values (b, kok, yazi, alinan) returning id into n;
  update public.gonderi set son = now() where id = kok;
  return n; end $$;
create or replace function public.gonderi_duzenle(hangi bigint, yazi text, bas text default null, bol text default null) returns void language plpgsql security definer set search_path = '' as $$
declare b uuid := public.uye_sart(); g public.gonderi; begin
  select * into g from public.gonderi where id = hangi and uye = b for update;
  if g.id is null then raise exception 'gonderi_yok'; end if;
  if g.duzenli > now() - interval '5 seconds' then raise exception 'cok_hizli'; end if;
  if exists (select 1 from public.gonderi k where k.id = coalesce(g.ust, g.id) and k.kilitli) and not public.mod_mi() then raise exception 'konu_kilitli'; end if;
  update public.gonderi set metin = public.yazi_sart(yazi), duzenli = now(), onayli = false,
    baslik = case when g.ust is null then public.baslik_sart(coalesce(bas, g.baslik)) end, bolum = case when g.ust is null then coalesce(bol, g.bolum) end where id = hangi; end $$;
create or replace function public.gonderi_sil(no bigint) returns void language plpgsql security definer set search_path = '' as $$
declare b uuid := auth.uid(); g public.gonderi; begin
  if b is null or not public.iki_adim() then raise exception 'giris_gerek' using errcode = '42501'; end if;
  select * into g from public.gonderi x where x.id = no and (x.uye = b or public.mod_dokunur(x.uye)) for update;
  if g.id is null then if exists(select 1 from public.gonderi x where x.id = no) then raise exception 'yetki_yok' using errcode = '42501'; end if; return; end if;
  if g.uye <> b then perform public.mod_yaz('sil', g.ust, g.uye, coalesce(g.baslik || ': ', '') || g.metin); end if;
  delete from public.gonderi where id = no;
  if g.ust is not null then update public.gonderi k set son = coalesce((select max(y.t) from public.gonderi y where y.ust = g.ust), k.t) where k.id = g.ust; end if; end $$;
create or replace function public.yonetim_konu(hangi bigint, sabitle boolean, kilitle boolean, bol text) returns void language plpgsql security definer set search_path = '' as $$
declare g public.gonderi; begin perform public.mod_sart(); select * into g from public.gonderi where id = hangi and ust is null for update;
  if g.id is null then raise exception 'gonderi_yok'; end if;
  update public.gonderi set sabit = sabitle, kilitli = kilitle, bolum = bol where id = hangi;
  perform public.mod_yaz(case when g.bolum <> bol then 'tasi' when g.sabit <> sabitle then case when sabitle then 'sabitle' else 'sabit_kaldir' end when kilitle then 'kilitle' else 'kilit_ac' end, hangi, g.uye, g.baslik); end $$;
create or replace function public.yonetim_sikayet() returns table (id bigint, uye uuid, ad text, metin text, t timestamptz, sayi bigint, nedenler text[])
language plpgsql stable security definer set search_path = '' as $$
#variable_conflict use_column
begin
  perform public.mod_sart();
  return query select g.id, g.uye, u.ad, coalesce(g.baslik || E'\n', '') || g.metin, g.t, count(*), array_agg(s.neden) filter (where s.neden <> '')
    from public.sikayet s join public.gonderi g on g.id = s.gonderi join public.uyeler u on u.id = g.uye where not g.onayli
    group by g.id, u.ad order by count(*) desc, max(s.t) desc limit 100; end $$;
create or replace function public.yonetim_onayla(hangi bigint) returns void language plpgsql security definer set search_path = '' as $$
begin perform public.mod_sart(); update public.gonderi set onayli = true where id = hangi; delete from public.sikayet where gonderi = hangi; end $$;
create or replace function public.konu_etiketle(hangi bigint, et text) returns void language plpgsql security definer set search_path = '' as $$
declare b uuid := public.uye_sart(); begin
  if et is not null and et not in ('soru','tartisma','rehber','inceleme','duyuru') or et = 'duyuru' and not public.mod_mi() then raise exception 'gecersiz'; end if;
  update public.gonderi set etiket = et where id = hangi and ust is null and (uye = b or public.mod_mi()); if not found then raise exception 'gonderi_yok'; end if; end $$;
create or replace function public.cozum_sec(kok bigint, hangi bigint default null) returns void language plpgsql security definer set search_path = '' as $$
declare b uuid := public.uye_sart(); begin
  if hangi is not null and not exists (select 1 from public.gonderi y where y.id = hangi and y.ust = kok and public.gonderi_gorunur(y.id)) then raise exception 'gonderi_yok'; end if;
  update public.gonderi set cozum = hangi, cozum_t = case when hangi is not null then now() end where id = kok and ust is null and (uye = b or public.mod_mi()) and (hangi is null or bolum = 'yardim' or etiket = 'soru'); if not found then raise exception 'gonderi_yok'; end if; end $$;

-- Düzenleme geçmişi: eski hâl kendiliğinden saklanır (yazı başına en çok 20). Yalnız yazan ve moderatör görür
create or replace function public.gonderi_sakla() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.metin is distinct from old.metin or (new.baslik is not null and old.baslik is not null and new.baslik <> old.baslik) then
    insert into public.gonderi_eski (gonderi, baslik, metin) values (old.id, old.baslik, old.metin);
    delete from public.gonderi_eski e where e.gonderi = old.id and e.id not in (select z.id from public.gonderi_eski z where z.gonderi = old.id order by z.id desc limit 20);
  end if; return null; end $$;
drop trigger if exists gonderi_sakla on public.gonderi;
create trigger gonderi_sakla after update of metin, baslik on public.gonderi for each row execute function public.gonderi_sakla();
create or replace function public.gonderi_gecmis(no bigint) returns json language plpgsql stable security definer set search_path = '' as $$
declare b uuid := public.uye_sart(); begin
  if not exists (select 1 from public.gonderi g where g.id = no and (g.uye = b or public.mod_mi())) then raise exception 'gonderi_yok'; end if;
  return (select coalesce(json_agg(json_build_object('baslik', e.baslik, 'metin', e.metin, 't', e.t) order by e.id desc), '[]') from public.gonderi_eski e where e.gonderi = no); end $$;

-- Birleştirme: ilk konunun başı ve yanıtları ikinci konuya yanıt olarak geçer, eski bağlantılar yeni yerini bulur. Anketi varsa kalkar
create or replace function public.konu_birlestir(kimden bigint, kime bigint) returns void language plpgsql security definer set search_path = '' as $$
declare a public.gonderi; z public.gonderi; begin
  perform public.mod_sart();
  perform 1 from public.gonderi where id in (kimden, kime) order by id for update;
  select * into a from public.gonderi where id = kimden and ust is null; select * into z from public.gonderi where id = kime and ust is null;
  if a.id is null or z.id is null or a.id = z.id then raise exception 'gonderi_yok'; end if;
  if not public.mod_dokunur(a.uye) then raise exception 'yetki_yok'; end if;
  update public.gonderi set ust = kime where ust = kimden;
  delete from public.gonderi_oy where gonderi = kimden;
  update public.gonderi set ust = kime, baslik = null, bolum = null, sabit = false, kilitli = false, etiket = null, cozum = null, cozum_t = null, secenek = null, oyun = null, oyun_ad = null, puan = null, arti = null, eksi = null where id = kimden;
  update public.gonderi set son = (select max(y.t) from public.gonderi y where y.ust = kime) where id = kime;
  insert into public.konu_izle (konu, uye, acik) select kime, uye, acik from public.konu_izle where konu = kimden on conflict do nothing;
  insert into public.konu_bakis as v (konu, n) select kime, n from public.konu_bakis where konu = kimden on conflict (konu) do update set n = v.n + excluded.n;
  delete from public.konu_izle where konu = kimden; delete from public.konu_okuma where konu = kimden; delete from public.konu_bakis where konu = kimden;
  perform public.mod_yaz('birlestir', kime, a.uye, a.baslik || ' > ' || z.baslik); end $$;

-- Yanıtları başka konuya taşır ya da (kime boşsa) en eskisini yeni bir konunun başı yapar. Yazıların gittiği konuyu döndürür
create or replace function public.yanit_tasi(kok bigint, hangiler bigint[], kime bigint default null, bas text default null, bol text default null) returns bigint language plpgsql security definer set search_path = '' as $$
declare l bigint[]; h bigint := kime; s uuid; k public.gonderi; begin
  perform public.mod_sart();
  perform 1 from public.gonderi where id in (kok, kime) order by id for update;
  select * into k from public.gonderi where id = kok and ust is null;
  select array_agg(y.id order by y.id) into l from public.gonderi y where y.ust = kok and y.id = any (hangiler[1:100]);
  if k.id is null or l is null then raise exception 'gonderi_yok'; end if;
  if exists (select 1 from public.gonderi y where y.id = any (l) and not public.mod_dokunur(y.uye)) then raise exception 'yetki_yok'; end if;
  if h is null then
    h := l[1]; bas := public.baslik_sart(bas); if bol is null or bol not in ('genel','oyun','oneri','haber','yardim','site') then raise exception 'gecersiz'; end if;
    update public.gonderi set ust = null, baslik = bas, bolum = bol, alinti = null where id = h;
  elsif h = kok or not exists (select 1 from public.gonderi where id = h and ust is null) then raise exception 'gonderi_yok'; end if;
  update public.gonderi set ust = h where id = any (l) and id <> h;
  update public.gonderi g set son = coalesce((select max(y.t) from public.gonderi y where y.ust = g.id), g.t) where g.id in (h, kok);
  update public.gonderi set cozum = null, cozum_t = null where id = kok and cozum = any (l);
  insert into public.konu_izle (konu, uye) select distinct h, y.uye from public.gonderi y where y.id = any (l) on conflict do nothing;
  select uye into s from public.gonderi where id = l[1];
  perform public.mod_yaz(case when kime is null then 'ayir' else 'yanit_tasi' end, h, s, cardinality(l) || ': ' || k.baslik); return h; end $$;

-- Toplu işlem (en çok 20 konu). deger: taşımada bölüm, etikette etiket adı
create or replace function public.konu_toplu(hangiler bigint[], ne text, deger text default null) returns int language plpgsql security definer set search_path = '' as $$
declare g public.gonderi; n int := 0; begin
  perform public.mod_sart();
  if ne not in ('kilitle','kilit_ac','sabitle','sabit_kaldir','tasi','etiket','sil') or cardinality(hangiler) > 20
    or ne = 'tasi' and (deger is null or deger not in ('genel','oyun','oneri','haber','yardim','site')) then raise exception 'gecersiz'; end if;
  for g in select * from public.gonderi where id = any (hangiler) and ust is null order by id for update loop
    if ne = 'sil' then if not public.mod_dokunur(g.uye) then raise exception 'yetki_yok'; end if; delete from public.gonderi where id = g.id;
    else update public.gonderi set kilitli = case ne when 'kilitle' then true when 'kilit_ac' then false else kilitli end, sabit = case ne when 'sabitle' then true when 'sabit_kaldir' then false else sabit end,
      bolum = case when ne = 'tasi' then deger else bolum end, etiket = case when ne = 'etiket' then nullif(deger, '') else etiket end where id = g.id; end if;
    perform public.mod_yaz(ne, case when ne <> 'sil' then g.id end, g.uye, g.baslik); n := n + 1;
  end loop; return n; end $$;

-- İnceleme: 1-10 puan, en çok beşer artı ve eksi. Yalnız konuyu açan yazar; etiketi İnceleme olmayan konuda silinir
create or replace function public.konu_ek(hangi bigint, p int default null, a text[] default null, e text[] default null) returns void language plpgsql security definer set search_path = '' as $$
declare b uuid := public.uye_sart(); g public.gonderi; begin
  select * into g from public.gonderi where id = hangi and ust is null and uye = b for update; if g.id is null then raise exception 'gonderi_yok'; end if;
  a := array(select left(btrim(regexp_replace(x, '\s+', ' ', 'g')), 80) from unnest(a[1:5]) x where btrim(coalesce(x, '')) <> ''); e := array(select left(btrim(regexp_replace(x, '\s+', ' ', 'g')), 80) from unnest(e[1:5]) x where btrim(coalesce(x, '')) <> '');
  if g.etiket is distinct from 'inceleme' then p := null; a := '{}'; e := '{}'; end if;
  if p not between 1 and 10 then raise exception 'gecersiz'; end if;
  if (g.puan, coalesce(g.arti, '{}'), coalesce(g.eksi, '{}')) is not distinct from (p::smallint, a, e) then return; end if;
  update public.gonderi set puan = p, arti = nullif(a, '{}'), eksi = nullif(e, '{}'), onayli = false where id = hangi; end $$;

-- Gelişmiş arama: yazıları (konu ve yanıt) bulur. nerede: hepsi, baslik, konu, yanit. Yazılan her kelime geçmeli
create or replace function public.forum_ara(aranan text default null, yazar text default null, bol text default null, et text default null, t1 date default null, t2 date default null, nerede text default 'hepsi', sira text default 'yeni', atla int default 0) returns json language sql stable security definer set search_path = '' as $$
  with a as materialized (select array(select w from regexp_split_to_table(public.duzle(left(btrim(coalesce(aranan, '')), 80)), '\s+') w where w <> '' limit 6) as w),
  f as materialized (select g.id, g.uye, u.ad, k.id as konu, k.baslik, k.bolum, k.etiket, g.ust, g.metin, g.t, a.w[1] as ilk, (select count(*) from public.gonderi_begeni x where x.gonderi = g.id) as tp
    from a, public.gonderi g join public.gonderi k on k.id = coalesce(g.ust, g.id) join public.uyeler u on u.id = g.uye
    where (cardinality(a.w) > 0 or yazar is not null or et is not null or t1 is not null or t2 is not null) and (yazar is null or public.duzle(u.ad) = public.duzle(yazar)) and (bol is null or k.bolum = bol) and (et is null or k.etiket = et)
      and (t1 is null or g.t >= t1) and (t2 is null or g.t < t2 + 1) and (nerede not in ('baslik', 'konu') or g.ust is null) and (nerede <> 'yanit' or g.ust is not null)
      and not exists (select 1 from unnest(a.w) w where strpos(public.duzle(case when nerede = 'baslik' then g.baslik else coalesce(g.baslik, '') || ' ' || g.metin || ' ' || coalesce(g.oyun_ad, '') end), w) = 0)
      and public.gonderi_gorunur(g.id) and (g.ust is null or public.gonderi_gorunur(k.id))),
  s as (select f.*, row_number() over (order by case when sira = 'tepki' then f.tp end desc nulls last, case when sira = 'eski' then f.id end, f.id desc) as no from f)
  select json_build_object('toplam', (select count(*) from f), 'l', (select coalesce(json_agg(json_build_object('id', s.id, 'uye', s.uye, 'ad', s.ad, 'konu', s.konu, 'baslik', s.baslik, 'bolum', s.bolum, 'etiket', s.etiket, 'yanit', s.ust is not null, 't', s.t, 'tepki', s.tp,
      'ozet', case when q.p > 80 then '…' else '' end || substring(s.metin from greatest(1, q.p - 70) for 240), 'sira', case when s.ust is not null then (select count(*) from public.gonderi y where y.ust = s.ust and y.id < s.id and public.gonderi_gorunur(y.id)) end) order by s.no), '[]')
    from (select * from s where no > least(greatest(atla, 0), 10000) order by no limit 20) s, lateral (select coalesce(strpos(public.duzle(s.metin), s.ilk), 0) as p) q)) $$;

-- Haftanın konuları: son 7 günde en çok tepki alan ve en çok kişinin yazdığı konular
-- Arama motoru sayfaları için: herkese açık konular, içerik değişince değişen iz ve son yazı zamanı
create or replace function public.forum_harita() returns json language sql stable security definer set search_path = '' as $$
  with k as materialized (select g.* from public.gonderi g where g.ust is null and public.gonderi_gorunur(g.id) order by g.son desc limit 3000)
  select coalesce(json_agg(json_build_object('id', k.id, 'iz', md5(concat_ws('|', k.baslik, k.bolum, k.etiket, k.oyun_ad, k.puan, k.arti::text, k.eksi::text, k.secenek::text, k.cozum, s.iz)), 't', s.t) order by k.id), '[]')
  from k cross join lateral (select md5(string_agg(concat_ws('|', g.id, u.ad, g.alinti, g.metin), '|' order by g.id)) as iz, max(coalesce(g.duzenli, g.t)) as t
    from public.gonderi g join public.uyeler u on u.id = g.uye where g.id = k.id or (g.ust = k.id and public.gonderi_gorunur(g.id))) s $$;
create or replace function public.forum_hafta() returns json language sql stable security definer set search_path = '' as $$
  with t as (select coalesce(g.ust, g.id) as konu, count(*) as n from public.gonderi_begeni x join public.gonderi g on g.id = x.gonderi where x.t > now() - interval '7 days' and x.uye <> g.uye and not public.yasakli(x.uye) group by 1),
  y as (select g.ust as konu, count(distinct g.uye) as n from public.gonderi g join public.gonderi k on k.id = g.ust where g.t > now() - interval '7 days' and g.uye <> k.uye and public.gonderi_gorunur(g.id) group by 1),
  p as (select k.id, k.baslik, k.bolum, k.uye, coalesce(t.n, 0) as tepki, coalesce(y.n, 0) as yazan from public.gonderi k left join t on t.konu = k.id left join y on y.konu = k.id where k.ust is null and not k.sabit and coalesce(t.n, 0) * 2 + coalesce(y.n, 0) * 3 >= 2 and public.gonderi_gorunur(k.id)
    order by coalesce(t.n, 0) * 2 + coalesce(y.n, 0) * 3 desc, k.son desc limit 5)
  select coalesce(json_agg(json_build_object('id', p.id, 'baslik', p.baslik, 'bolum', p.bolum, 'uye', p.uye, 'ad', u.ad, 'tepki', p.tepki, 'yazan', p.yazan) order by p.tepki * 2 + p.yazan * 3 desc), '[]') from p join public.uyeler u on u.id = p.uye $$;

create or replace function public.forum_konular(bol text default null, sira text default 'son', aranan text default null, hangi text default null, kim text default null, atla int default 0, suz text default null, et text default null)
returns json language sql stable security definer set search_path = '' as $$
  with a as materialized (select public.duzle(left(btrim(coalesce(aranan, '')), 80)) as s, auth.uid() as b, public.forum_taban(auth.uid()) as tb),
  k as materialized (select g.*, u.ad as yazan_ad, (select count(*) from public.gonderi y where y.ust = g.id and public.gonderi_gorunur(y.id)) as ys,
      coalesce((select v.n from public.konu_bakis v where v.konu = g.id), 0) as bk,
      coalesce(a.b is not null and g.son > a.tb and g.son > coalesce((select o.t from public.konu_okuma o where o.konu = g.id and o.uye = a.b), '-infinity'), false) as yeni,
      exists (select 1 from public.konu_izle i where i.konu = g.id and i.uye = a.b and i.acik) as iz
    from a, public.gonderi g join public.uyeler u on u.id = g.uye
    where g.ust is null and (bol is null or g.bolum = bol) and (hangi is null or g.oyun = hangi) and (kim is null or u.ad = kim) and (et is null or g.etiket = et) and public.gonderi_gorunur(g.id)
      and (a.s = '' or strpos(public.duzle(g.baslik || ' ' || g.metin || ' ' || coalesce(g.oyun_ad, '')), a.s) > 0
        or exists (select 1 from public.gonderi y where y.ust = g.id and strpos(public.duzle(y.metin), a.s) > 0 and public.gonderi_gorunur(y.id)))
      and (suz is distinct from 'yazdigim' or g.uye = a.b or exists (select 1 from public.gonderi y where y.ust = g.id and y.uye = a.b))),
  f as materialized (select * from k where (sira <> 'bos' or ys = 0) and (suz is distinct from 'okunmamis' or yeni) and (suz is distinct from 'izledigim' or iz)),
  p as (select f.*, row_number() over (order by (f.sabit and sira = 'son' and (select s from a) = '' and kim is null and suz is null) desc,
      case when sira = 'cok' then f.ys end desc, case when sira = 'bak' then f.bk end desc, case when sira in ('yeni', 'bos') then f.t else f.son end desc, f.id desc) as no from f),
  s as (select * from p order by no limit 20 offset least(greatest(atla, 0), 20000))
  select json_build_object('toplam', (select count(*) from f), 'l', coalesce((select json_agg(json_build_object('id', s.id, 'uye', s.uye, 'ad', s.yazan_ad, 'baslik', s.baslik, 'bolum', s.bolum, 'oyun', s.oyun, 'oyun_ad', s.oyun_ad,
    'anketli', s.secenek is not null, 'sabit', s.sabit, 'kilitli', s.kilitli, 'etiket', s.etiket, 'puan', s.puan, 'cozuldu', s.cozum is not null and public.gonderi_gorunur(s.cozum), 'yanit', s.ys, 'bakma', s.bk, 'yeni', s.yeni, 'izliyor', s.iz, 't', s.t, 'son', s.son, 'son_ad', x.ad, 'son_uye', x.uye) order by s.no)
    from s left join lateral (select u.ad, y.uye from public.gonderi y join public.uyeler u on u.id = y.uye where y.ust = s.id and public.gonderi_gorunur(y.id) order by y.id desc limit 1) x on true), '[]')) $$;
create or replace function public.gonderi_json(g public.gonderi) returns json language sql stable security definer set search_path = '' as $$
  select json_build_object('id', g.id, 'uye', g.uye, 'ad', (select u.ad from public.uyeler u where u.id = g.uye), 'metin', g.metin, 't', g.t, 'duzenli', g.duzenli, 'tepki', public.tepki_ozet(g.id),
    'kayitli', exists (select 1 from public.gonderi_kayit k where k.gonderi = g.id and k.uye = auth.uid()),
    'bahis', (select coalesce(json_agg(u.ad), '[]') from public.gonderi_bahis b join public.uyeler u on u.id = b.uye where b.gonderi = g.id),
    'eski', case when g.uye = auth.uid() or public.mod_mi() then (select count(*) from public.gonderi_eski z where z.gonderi = g.id) end, 'alinti_konu', coalesce(a.ust, a.id),
    'alinti', a.id, 'alinti_ad', (select u.ad from public.uyeler u where u.id = a.uye), 'alinti_metin', left(a.metin, 400),
    'alinti_sira', case when a.ust is not null then (select count(*) from public.gonderi y where y.ust = a.ust and y.id < a.id and public.gonderi_gorunur(y.id)) end)
  from (select 1) q left join public.gonderi a on a.id = g.alinti and public.gonderi_gorunur(a.id) $$;
create or replace function public.konu_oku(hangi bigint, atla int default 0) returns json language sql stable security definer set search_path = '' as $$
  with k as (select * from public.gonderi where id = hangi and ust is null and public.gonderi_gorunur(id)), b as (select auth.uid() as id, public.forum_taban(auth.uid()) as tb),
  y as materialized (select x.id, x.t, row_number() over (order by x.id) - 1 as no from public.gonderi x where x.ust = hangi and exists (select 1 from k) and public.gonderi_gorunur(x.id)),
  s as materialized (select g.*, y.no from y join public.gonderi g on g.id = y.id where y.no >= greatest(atla, 0) and y.no < greatest(atla, 0) + 20),
  w as (select uye from s union select uye from k)
  select case when exists (select 1 from k) then json_build_object(
    'konu', (select public.gonderi_json(g)::jsonb || jsonb_build_object('baslik', k.baslik, 'bolum', k.bolum, 'oyun', k.oyun, 'oyun_ad', k.oyun_ad, 'secenek', k.secenek, 'sabit', k.sabit, 'kilitli', k.kilitli, 'etiket', k.etiket, 'puan', k.puan, 'arti', k.arti, 'eksi', k.eksi,
        'oylar', case when k.secenek is not null then (select jsonb_agg(c order by n) from (select n, count(o.uye) as c from generate_series(0, cardinality(k.secenek) - 1) n left join public.gonderi_oy o on o.gonderi = k.id and o.no = n and not public.yasakli(o.uye) group by n) z) end,
        'oyum', (select o.no from public.gonderi_oy o, b where o.gonderi = k.id and o.uye = b.id), 'yanit', (select count(*) from y), 'bakma', coalesce((select v.n from public.konu_bakis v where v.konu = k.id), 0),
        'izliyor', exists (select 1 from public.konu_izle i, b where i.konu = k.id and i.uye = b.id and i.acik),
        'ilk', (select min(y.no) from y, b where b.id is not null and y.t > b.tb and y.t > coalesce((select o.t from public.konu_okuma o where o.konu = k.id and o.uye = b.id), '-infinity')),
        'cozum', (select jsonb_build_object('id', c.id, 'ad', u.ad, 'uye', c.uye, 'metin', left(c.metin, 600), 't', c.t, 'sira', y.no) from y join public.gonderi c on c.id = y.id join public.uyeler u on u.id = c.uye where c.id = k.cozum))
      from k join public.gonderi g on g.id = k.id),
    'yanit', (select coalesce(json_agg(public.gonderi_json(g) order by s.no), '[]') from s join public.gonderi g on g.id = s.id),
    'yazan', (select coalesce(json_object_agg(u.id, json_build_object('olus', u.olus, 'mesaj', (select count(*) from public.gonderi x where x.uye = u.id and public.gonderi_gorunur(x.id) and (x.ust is null or public.gonderi_gorunur(x.ust))),
        'tepki', (select count(*) from public.gonderi_begeni t join public.gonderi x on x.id = t.gonderi where x.uye = u.id and t.uye <> u.id and public.gonderi_gorunur(x.id)),
        'cozum', (select count(*) from public.gonderi c join public.gonderi x on x.id = c.cozum where x.uye = u.id and c.uye <> u.id and public.gonderi_gorunur(x.id)), 'imza', (select i.metin from public.imza i where i.uye = u.id))), '{}')
      from w join public.uyeler u on u.id = w.uye)) end $$;

-- Profil duvarı: üyeler birbirinin sayfasına yazar, altına yanıt verir. Yazan, sayfanın sahibi ve moderatör silebilir
create or replace function public.duvar_gorunur(no bigint) returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.duvar d where d.id = no and not public.yasakli(d.uye) and not public.yasakli(d.sahip) and not exists (select 1 from public.engel e where e.uye = auth.uid() and e.kimi = d.uye)
    and (d.onayli or d.uye = auth.uid() or public.mod_mi() or (select count(*) from public.duvar_sikayet s where s.duvar = d.id) < 3)) $$;
create or replace function public.duvar_yazar(kim uuid) returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.uyeler u where u.id = kim and auth.uid() is not null and (u.id = auth.uid() or (u.duvar and not public.yasakli(u.id) and not exists (select 1 from public.engel e where e.uye = u.id and e.kimi = auth.uid() or e.uye = auth.uid() and e.kimi = u.id)))) $$;
create or replace function public.duvar_oku(kim uuid, once bigint default null) returns json language sql stable security definer set search_path = '' as $$
  with s as materialized (select d.* from public.duvar d where d.sahip = kim and d.ust is null and (once is null or d.id < once) and public.duvar_gorunur(d.id) order by d.id desc limit 11)
  select json_build_object('yaz', public.duvar_yazar(kim), 'acik', (select u.duvar from public.uyeler u where u.id = kim), 'daha', (select count(*) > 10 from s), 'l', (select coalesce(json_agg(json_build_object('id', s.id, 'uye', s.uye, 'ad', u.ad, 'metin', s.metin, 't', s.t, 'sil', coalesce(s.uye = auth.uid() or s.sahip = auth.uid(), false) or public.mod_dokunur(s.uye),
    'alt', (select coalesce(json_agg(json_build_object('id', y.id, 'uye', y.uye, 'ad', w.ad, 'metin', y.metin, 't', y.t, 'sil', coalesce(y.uye = auth.uid() or y.sahip = auth.uid(), false) or public.mod_dokunur(y.uye)) order by y.id), '[]') from (select * from public.duvar v where v.ust = s.id and public.duvar_gorunur(v.id) order by v.id desc limit 30) y join public.uyeler w on w.id = y.uye)) order by s.id desc), '[]')
    from (select * from s order by id desc limit 10) s join public.uyeler u on u.id = s.uye)) $$;
create or replace function public.duvar_yaz(kim uuid, yazi text, kok bigint default null) returns bigint language plpgsql security definer set search_path = '' as $$
declare b uuid := public.uye_sart(); n bigint; begin
  yazi := regexp_replace(btrim(coalesce(yazi, ''), E' \n\r\t'), E'\n{3,}', E'\n\n', 'g'); if yazi = '' or length(yazi) > 500 then raise exception 'gecersiz'; end if;
  if not public.duvar_yazar(kim) then raise exception 'duvar_kapali'; end if;
  if kok is not null and not exists (select 1 from public.duvar d where d.id = kok and d.sahip = kim and d.ust is null and public.duvar_gorunur(d.id) and not exists (select 1 from public.engel e where e.uye = d.uye and e.kimi = b)) then raise exception 'gonderi_yok'; end if;
  perform pg_advisory_xact_lock(hashtextextended(b::text, 9));
  if (select count(*) from public.duvar where uye = b and t > now() - interval '1 minute') >= 4 or (select count(*) from public.duvar where uye = b and t > now() - interval '1 day') >= 60
    or exists (select 1 from public.duvar where uye = b and metin = yazi and t > now() - interval '10 minutes') then raise exception 'cok_hizli'; end if;
  insert into public.duvar (sahip, uye, ust, metin) values (kim, b, kok, yazi) returning id into n; return n; end $$;
create or replace function public.duvar_sil(no bigint) returns void language plpgsql security definer set search_path = '' as $$
declare b uuid := auth.uid(); d public.duvar; begin
  if b is null or not public.iki_adim() then raise exception 'giris_gerek' using errcode = '42501'; end if;
  select * into d from public.duvar where id = no for update; if d.id is null then return; end if;
  if d.uye <> b and d.sahip <> b then if not public.mod_dokunur(d.uye) then raise exception 'yetki_yok'; end if; perform public.mod_yaz('duvar_sil', null, d.uye, d.metin); end if;
  delete from public.duvar where id = no; end $$;
create or replace function public.duvar_bildir(hangi bigint, yazi text default '') returns void language plpgsql security definer set search_path = '' as $$
declare b uuid := public.uye_sart(); begin
  if (select count(*) from public.duvar_sikayet where uye = b and t > now() - interval '1 day') >= 20 then raise exception 'cok_hizli'; end if;
  if not public.duvar_gorunur(hangi) or exists (select 1 from public.duvar where id = hangi and uye = b) then raise exception 'gonderi_yok'; end if;
  insert into public.duvar_sikayet (duvar, uye, neden) values (hangi, b, left(btrim(coalesce(yazi, '')), 300)) on conflict do nothing; end $$;
create or replace function public.duvar_onayla(hangi bigint) returns void language plpgsql security definer set search_path = '' as $$
begin perform public.mod_sart(); update public.duvar set onayli = true where id = hangi; delete from public.duvar_sikayet where duvar = hangi; end $$;
create or replace function public.duvar_ayar(acik boolean) returns void language plpgsql security definer set search_path = '' as $$
declare b uuid := public.uye_sart(); begin update public.uyeler set duvar = coalesce(duvar_ayar.acik, true) where id = b; end $$;

-- Grup mesajı: en çok 20 kişi. Mesaja kapalı, engelli ya da gruptan ayrılmış üye eklenemez; sonradan katılan eski mesajları görmez
create or replace function public.grup_ekle_ic(g bigint, b uuid, kimler uuid[]) returns int language plpgsql security definer set search_path = '' as $$
declare s bigint := coalesce((select max(id) from public.grup_mesaj where grup = g), 0); n int; begin
  if (select count(*) from public.grup_uye where grup = g and not cikti) + coalesce(cardinality(kimler), 0) > 20 then raise exception 'grup_dolu'; end if;
  insert into public.grup_uye (grup, uye, bas, okunan) select g, u.id, s, s from public.uyeler u where u.id = any (kimler) and u.id <> b and (u.mesaj or public.yonetici_mi()) and not public.yasakli(u.id)
    and not exists (select 1 from public.engel e where e.uye = u.id and e.kimi = b or e.uye = b and e.kimi = u.id) on conflict do nothing;
  get diagnostics n = row_count; return n; end $$;
create or replace function public.grup_icinde(g bigint, b uuid) returns boolean language sql stable security definer set search_path = '' as $$ select exists (select 1 from public.grup_uye where grup = g and uye = b and not cikti) $$;
create or replace function public.grup_kur(isim text, kimler uuid[]) returns bigint language plpgsql security definer set search_path = '' as $$
declare b uuid := public.uye_sart(); n bigint; begin
  isim := btrim(regexp_replace(coalesce(isim, ''), '\s+', ' ', 'g')); if length(isim) not between 2 and 40 or coalesce(cardinality(kimler), 0) not between 1 and 19 then raise exception 'gecersiz'; end if;
  perform pg_advisory_xact_lock(hashtextextended(b::text, 10));
  if (select count(*) from public.grup where kuran = b and t > now() - interval '1 day') >= 5 then raise exception 'cok_hizli'; end if;
  insert into public.grup (ad, kuran) values (isim, b) returning id into n; insert into public.grup_uye (grup, uye) values (n, b);
  if public.grup_ekle_ic(n, b, kimler) = 0 then raise exception 'mesaj_kapali'; end if; return n; end $$;
create or replace function public.grup_ekle(g bigint, kimler uuid[]) returns int language plpgsql security definer set search_path = '' as $$
declare b uuid := public.uye_sart(); n int; begin
  perform 1 from public.grup where id = g and kuran = b for update; if not found then raise exception 'yetki_yok'; end if;
  n := public.grup_ekle_ic(g, b, kimler); if n = 0 then raise exception 'mesaj_kapali'; end if; return n; end $$;
create or replace function public.grup_ayrildi(g bigint, k uuid) returns void language plpgsql security definer set search_path = '' as $$
begin update public.grup_uye set cikti = true where grup = g and uye = k;
  if not exists (select 1 from public.grup_uye where grup = g and not cikti) then delete from public.grup where id = g;
  else update public.grup set kuran = (select uye from public.grup_uye where grup = g and not cikti order by t, uye limit 1) where id = g and (kuran = k or kuran is null); end if; end $$;
create or replace function public.grup_cik(g bigint) returns void language plpgsql security definer set search_path = '' as $$
declare b uuid := auth.uid(); begin if b is null or not public.iki_adim() or not public.grup_icinde(g, b) then raise exception 'grup_yok'; end if; perform public.grup_ayrildi(g, b); end $$;
create or replace function public.grup_cikar(g bigint, kim uuid) returns void language plpgsql security definer set search_path = '' as $$
declare b uuid := public.uye_sart(); begin if kim = b or not exists (select 1 from public.grup where id = g and kuran = b) then raise exception 'yetki_yok'; end if; perform public.grup_ayrildi(g, kim); end $$;
create or replace function public.grup_yolla(g bigint, yazi text) returns bigint language plpgsql security definer set search_path = '' as $$
declare b uuid := public.uye_sart(); n bigint; begin
  yazi := btrim(coalesce(yazi, ''), E' \n\r\t'); if yazi = '' or length(yazi) > 1000 then raise exception 'gecersiz'; end if;
  if not public.grup_icinde(g, b) then raise exception 'grup_yok'; end if;
  perform pg_advisory_xact_lock(hashtextextended(b::text, 7));
  if (select count(*) from public.grup_mesaj where uye = b and t > now() - interval '1 minute') >= 20 then raise exception 'cok_hizli'; end if;
  insert into public.grup_mesaj (grup, uye, metin) values (g, b, yazi) returning id into n; update public.grup_uye set okunan = n where grup = g and uye = b; return n; end $$;
create or replace function public.grup_gorunur(u uuid) returns boolean language sql stable security definer set search_path = '' as $$ select not public.yasakli(u) and not exists (select 1 from public.engel e where e.uye = auth.uid() and e.kimi = u) $$;
create or replace function public.gruplarim() returns json language sql stable security definer set search_path = '' as $$
  select coalesce(json_agg(json_build_object('id', g.id, 'ad', g.ad, 'kisi', (select count(*) from public.grup_uye x where x.grup = g.id and not x.cikti), 'metin', left(m.metin, 90), 'kim', m.ad, 't', coalesce(m.t, g.t),
    'okunmamis', (select count(*) from public.grup_mesaj o where o.grup = g.id and o.id > w.okunan and o.uye <> w.uye and public.grup_gorunur(o.uye))) order by coalesce(m.t, g.t) desc), '[]')
  from public.grup_uye w join public.grup g on g.id = w.grup left join lateral (select x.metin, x.t, u.ad from public.grup_mesaj x join public.uyeler u on u.id = x.uye where x.grup = g.id and x.id > w.bas and public.grup_gorunur(x.uye) order by x.id desc limit 1) m on true
  where w.uye = auth.uid() and not w.cikti and (select public.iki_adim()) $$;
-- Son 50 mesaj ve grubun üyeleri; en yeniler istenince okunmuş sayılır
create or replace function public.grup_oku(g bigint, once bigint default null) returns json language plpgsql security definer set search_path = '' as $$
declare b uuid := public.uye_sart(); begin
  if not public.grup_icinde(g, b) then raise exception 'grup_yok'; end if;
  if once is null then update public.grup_uye w set okunan = q.m from (select coalesce(max(id), 0) as m from public.grup_mesaj where grup = g) q where w.grup = g and w.uye = b and w.okunan < q.m; end if;
  return (select json_build_object('id', x.id, 'ad', x.ad, 'benim', coalesce(x.kuran = b, false), 'uyeler', (select json_agg(json_build_object('id', u.id, 'ad', u.ad, 'kuran', coalesce(u.id = x.kuran, false)) order by w.t, u.ad) from public.grup_uye w join public.uyeler u on u.id = w.uye where w.grup = g and not w.cikti),
    'l', (select coalesce(json_agg(json_build_object('id', m.id, 'uye', m.uye, 'ad', u.ad, 'metin', m.metin, 't', m.t, 'benden', m.uye = b) order by m.id), '[]') from (select * from public.grup_mesaj z where z.grup = g and (once is null or z.id < once) and z.id > (select w.bas from public.grup_uye w where w.grup = g and w.uye = b) and public.grup_gorunur(z.uye) order by z.id desc limit 50) m join public.uyeler u on u.id = m.uye)) from public.grup x where x.id = g); end $$;

-- Bildirimlere duvar yazıları da gelir. tur: duvar (sayfana yazıldı), duvar_yanit (duvar yazına yanıt geldi)
create or replace function public.forum_zil() returns json language sql stable security definer set search_path = '' as $$
  with b as (select auth.uid() as id, coalesce((select t from public.forum_bakis where uye = auth.uid()), '-infinity') as bk),
  y as (select y.id, k.id as konu, k.baslik, y.uye, y.metin, y.t, case when a.uye = b.id then 'alinti' when exists (select 1 from public.gonderi_bahis h where h.gonderi = y.id and h.uye = b.id) then 'bahis' when y.ust is null then 'konu' else 'yanit' end as tur, null::int as tepki, y.ust
    from b, public.gonderi y join public.gonderi k on k.id = coalesce(y.ust, y.id) left join public.gonderi a on a.id = y.alinti
    where b.id is not null and y.uye <> b.id and y.t > now() - interval '90 days' and (a.uye = b.id or exists (select 1 from public.gonderi_bahis h where h.gonderi = y.id and h.uye = b.id)
      or y.ust is not null and exists (select 1 from public.konu_izle i where i.konu = y.ust and i.uye = b.id and i.acik and y.t >= i.t)
      or y.ust is null and exists (select 1 from public.bolum_izle i where i.bolum = y.bolum and i.uye = b.id and y.t >= i.t))
      and public.gonderi_gorunur(y.id) and public.gonderi_gorunur(k.id) order by y.id desc limit 40),
  t as (select g.id, k.id as konu, k.baslik, x.uye, g.metin, x.t, 'tepki' as tur, x.tur::int as tepki, g.ust from b, public.gonderi_begeni x join public.gonderi g on g.id = x.gonderi join public.gonderi k on k.id = coalesce(g.ust, g.id)
    where g.uye = b.id and x.uye <> b.id and x.t > now() - interval '90 days' and not public.yasakli(x.uye) and not exists (select 1 from public.engel e where e.uye = b.id and e.kimi = x.uye) and public.gonderi_gorunur(k.id) order by x.t desc limit 40),
  c as (select g.id, k.id as konu, k.baslik, k.uye, g.metin, k.cozum_t as t, 'cozum' as tur, null::int as tepki, g.ust from b, public.gonderi g join public.gonderi k on k.id = g.ust and k.cozum = g.id
    where g.uye = b.id and k.uye <> b.id and k.cozum_t > now() - interval '90 days' and public.gonderi_gorunur(g.id) and public.gonderi_gorunur(k.id) order by k.cozum_t desc limit 20),
  v as (select d.id, null::bigint as konu, (select u.ad from public.uyeler u where u.id = d.sahip) as baslik, d.uye, d.metin, d.t, case when d.sahip = b.id then 'duvar' else 'duvar_yanit' end as tur, null::int as tepki, null::bigint as ust from b, public.duvar d left join public.duvar k on k.id = d.ust
    where b.id is not null and d.uye <> b.id and (d.sahip = b.id or k.uye = b.id) and d.t > now() - interval '90 days' and public.duvar_gorunur(d.id) order by d.id desc limit 30)
  select coalesce(json_agg(json_build_object('id', q.id, 'konu', q.konu, 'baslik', q.baslik, 'uye', q.uye, 'ad', u.ad, 'ozet', left(q.metin, 160), 'tur', q.tur, 'tepki', q.tepki, 'alintiladi', q.tur = 'alinti', 't', q.t, 'yeni', q.t > b.bk,
    'sira', case when q.ust is not null then (select count(*) from public.gonderi z where z.ust = q.ust and z.id < q.id and public.gonderi_gorunur(z.id)) end) order by q.t desc), '[]')
  from (select * from (select * from y union all select * from t union all select * from c union all select * from v) h order by h.t desc limit 50) q join public.uyeler u on u.id = q.uye, b $$;

-- İzinler: okumak serbest, yazmak giriş ister; iç işlevler dışarıya kapalı
do $$ declare f regprocedure; begin
  for f in select p.oid::regprocedure from pg_proc p where p.pronamespace = 'public'::regnamespace and p.proname in ('moderator_yap','mod_ozet','gonderi_gecmis','konu_birlestir','yanit_tasi','konu_toplu','konu_ek','duvar_yaz','duvar_sil','duvar_bildir','duvar_onayla','duvar_ayar','grup_kur','grup_ekle','grup_cik','grup_cikar','grup_yolla','gruplarim','grup_oku') loop
    execute format('revoke all on function %s from public, anon', f); execute format('grant execute on function %s to authenticated', f); end loop;
  for f in select p.oid::regprocedure from pg_proc p where p.pronamespace = 'public'::regnamespace and p.proname in ('forum_ara','forum_hafta','forum_harita','duvar_oku') loop
    execute format('revoke all on function %s from public', f); execute format('grant execute on function %s to anon, authenticated', f); end loop;
  for f in select p.oid::regprocedure from pg_proc p where p.pronamespace = 'public'::regnamespace and p.proname in ('mod_mi','mod_sart','mod_dokunur','mod_yaz','gonderi_sakla','duvar_gorunur','duvar_yazar','grup_ekle_ic','grup_icinde','grup_ayrildi','grup_gorunur') loop
    execute format('revoke all on function %s from public, anon, authenticated', f); end loop; end $$;
notify pgrst, 'reload schema';

-- Denetim: durum sütununda FORUM 3 KURULDU yazmalı, iki sayı da 0 olmalı
select case when to_regprocedure('public.forum_harita()') is not null and to_regprocedure('public.grup_oku(bigint,bigint)') is not null then 'FORUM 3 KURULDU' else 'EKSIK' end as durum, (select count(*) from pg_class where relnamespace = 'public'::regnamespace and relkind = 'r' and not relrowsecurity) as korumasiz_tablo,
  (select count(*) from pg_proc where pronamespace = 'public'::regnamespace and prosecdef and proconfig is null) as acik_islev;
