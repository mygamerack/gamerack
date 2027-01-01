-- Gamerack yedekleme. Supabase SQL Editor'e bütünüyle yapıştırılıp çalıştırılır.
-- Yeniden çalıştırmak zarar vermez; üyelere ve kayıtlara dokunmaz.
-- Yalnız yönetici, site şifresini yeniden yazarak okuyabilir. Giriş şifreleri ve iki adımlı giriş kodları yedeğe hiç girmez.

create table if not exists public.yedek_kayit (tek boolean primary key default true check (tek), t timestamptz not null default now(), satir bigint not null default 0);
alter table public.yedek_kayit enable row level security;
revoke all on public.yedek_kayit from public, anon, authenticated;

create or replace function public.yedek_sart(sifre text) returns void language plpgsql security definer set search_path = '' as $$
begin
  perform public.yonetici_sart();
  if not public.yonetici_mi() then raise exception 'yonetici_gerek' using errcode = '42501'; end if;
  if not exists (select 1 from auth.users u where u.id = auth.uid() and u.encrypted_password <> ''
      and extensions.crypt(coalesce(sifre, ''), u.encrypted_password) = u.encrypted_password) then
    perform pg_sleep(1); raise exception 'sifre_yanlis' using errcode = '28P01';
  end if; end $$;

-- Tablolar ve yaklaşık boyları; başka tabloların bağlı olduğu tablolar en sonda. Sonradan eklenen tablolar kendiliğinden gelir
create or replace function public.yedek_tablolar(sifre text) returns jsonb language plpgsql security definer set search_path = '' as $$
declare r record; n bigint; c jsonb := '[]'; begin
  perform public.yedek_sart(sifre);
  for r in select t.relname::text as ad, pg_table_size(t.oid) as boy,
      (select count(*) from pg_constraint f where f.confrelid = t.oid and f.contype = 'f') as bagli
    from pg_class t where t.relnamespace = 'public'::regnamespace and t.relkind = 'r' and t.relname <> 'yedek_kayit' order by 3, 1 loop
    execute format('select count(*) from public.%I', r.ad) into n;
    c := c || jsonb_build_object('ad', r.ad, 'n', n, 'boy', r.boy);
  end loop;
  return c || jsonb_build_object('ad', 'auth.users', 'n', (select count(*) from auth.users), 'boy', 0); end $$;

-- Birincil anahtar sırasıyla parça parça okur; "sonra" bir önceki parçanın son satırıdır
create or replace function public.yedek_al(sifre text, tablo text, sonra jsonb default null, adet int default 500) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare c jsonb; k text; kr text; o oid; begin
  perform public.yedek_sart(sifre);
  adet := least(greatest(adet, 1), 2000);
  if tablo = 'auth.users' then
    select jsonb_agg(to_jsonb(s)) into c from (select u.id, u.email, u.raw_user_meta_data, to_jsonb(u) -> 'email_confirmed_at' as email_confirmed_at, to_jsonb(u) -> 'created_at' as created_at
      from auth.users u where sonra is null or u.id > (sonra ->> 'id')::uuid order by u.id limit adet) s;
    return coalesce(c, '[]');
  end if;
  select t.oid into o from pg_class t where t.relnamespace = 'public'::regnamespace and t.relkind = 'r' and t.relname = tablo and tablo <> 'yedek_kayit';
  if o is null then raise exception 'tablo_yok'; end if;
  select string_agg(format('t.%I', a.attname), ', ' order by s.n), string_agg(format('r.%I', a.attname), ', ' order by s.n) into k, kr
    from pg_index i, unnest(i.indkey::int2[]) with ordinality s(no, n), pg_attribute a where i.indrelid = o and i.indisprimary and a.attrelid = o and a.attnum = s.no;
  if k is null then raise exception 'anahtar_yok'; end if;
  execute format('select jsonb_agg(to_jsonb(s)) from (select t.* from public.%1$I t where $1 is null or (%2$s) > (select %3$s from jsonb_populate_record(null::public.%1$I, $1) r) order by %2$s limit $2) s', tablo, k, kr)
    into c using sonra, adet;
  return coalesce(c, '[]'); end $$;

create or replace function public.yedek_bitti(n bigint) returns void language plpgsql security definer set search_path = '' as $$
begin perform public.yonetici_sart();
  insert into public.yedek_kayit(tek, t, satir) values (true, now(), n) on conflict (tek) do update set t = now(), satir = excluded.satir; end $$;
create or replace function public.yedek_son() returns timestamptz language plpgsql stable security definer set search_path = '' as $$
begin perform public.yonetici_sart(); return (select t from public.yedek_kayit); end $$;

revoke all on function public.yedek_sart(text), public.yedek_tablolar(text), public.yedek_al(text, text, jsonb, int), public.yedek_bitti(bigint), public.yedek_son() from public, anon, authenticated;
grant execute on function public.yedek_tablolar(text), public.yedek_al(text, text, jsonb, int), public.yedek_bitti(bigint), public.yedek_son() to authenticated;
notify pgrst, 'reload schema';

-- Denetim: iki sayı da 0 olmalı
select (select count(*) from pg_class where relnamespace = 'public'::regnamespace and relkind = 'r' and not relrowsecurity) as korumasiz_tablo,
  (select count(*) from pg_proc where pronamespace = 'public'::regnamespace and prosecdef and proconfig is null) as acik_islev;
