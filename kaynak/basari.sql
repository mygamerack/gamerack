-- Gamerack: seviye ve kazanılan rozetler. uyekart.sql'den sonra, Supabase SQL Editor'e bütünüyle yapıştırılıp çalıştırılır. Yeniden çalıştırmak zarar vermez; yeni tablo açmaz, sayılar her seferinde gerçek kayıtlardan çıkar.
create or replace function public.uye_seviye(kimler uuid[]) returns table (id uuid, olus timestamptz, konu bigint, yanit bigint, begeni bigint, yorum bigint, anket bigint, oyun bigint, bitti bigint, saat numeric, puan bigint)
language sql stable security definer set search_path = '' as $$
  select s.*, (s.konu * 10 + s.yanit * 4 + s.begeni * 3 + s.yorum * 6 + s.anket + least(coalesce(s.bitti, 0), 200) * 3 + least(coalesce(s.oyun, 0), 300)
    + greatest(0, extract(day from now() - s.olus)::int / 30) * 5)::bigint
  from (select u.id, u.olus,
      (select count(*) from public.gonderi g where g.uye = u.id and g.ust is null and public.gonderi_gorunur(g.id)) as konu,
      (select count(*) from public.gonderi g where g.uye = u.id and g.ust is not null and public.gonderi_gorunur(g.id) and public.gonderi_gorunur(g.ust)) as yanit,
      (select count(*) from public.gonderi_begeni b join public.gonderi g on g.id = b.gonderi where g.uye = u.id and b.uye <> u.id and public.gonderi_gorunur(g.id)) as begeni,
      (select count(*) from public.yorum y where y.uye = u.id and btrim(y.c) <> '') as yorum,
      (select count(*) from public.anket_oy a where a.uye = u.id) as anket,
      -- Kütüphanesi gizli üyenin oyun sayıları verilmez ve puanına eklenmez
      k.oyun, k.bitti, k.saat
    from public.uyeler u left join lateral (select count(*) as oyun, count(*) filter (where z.v ->> 'st' in ('0', '6')) as bitti,
        coalesce(round(sum(case when jsonb_typeof(z.v -> 'h') = 'number' and z.v ->> 'st' not in ('4', '5') then least(greatest((z.v ->> 'h')::numeric, 0), 99999) else 0 end)), 0) as saat
      from public.kutuphane z where z.uye = u.id) k on u.acik
    where u.id = any (kimler[1:60]) and (not public.yasakli(u.id) or public.yonetici_mi())) s $$;
revoke all on function public.uye_seviye(uuid[]) from public; grant execute on function public.uye_seviye(uuid[]) to anon, authenticated;
notify pgrst, 'reload schema';

-- Denetim: iki sayı da 0 olmalı
select (select count(*) from pg_class where relnamespace = 'public'::regnamespace and relkind = 'r' and not relrowsecurity) as korumasiz_tablo,
  (select count(*) from public.uyeler u where not public.yasakli(u.id) and not exists (select 1 from public.uye_seviye(array[u.id]))) as eksik;
