-- Run after the migration. This script never creates records or changes policies.
begin read only;
set local role authenticated;
set local statement_timeout = '20s';

do $test$
declare
  sample record;
  signature regprocedure;
  shop uuid;
  term text;
begin
  if not row_security_active('public.products') or not row_security_active('public.shops') then
    raise exception 'Expected RLS for the authenticated role';
  end if;

  foreach signature in array array[
    'private.makanak_name_key_v1(text)'::regprocedure,
    'private.makanak_name_pattern_v1(text)'::regprocedure,
    'public.makanak_search_products_v1(uuid,text)'::regprocedure,
    'public.makanak_search_shops_v1(text)'::regprocedure
  ] loop
    if not has_function_privilege(current_user, signature, 'execute')
       or has_function_privilege('anon', signature, 'execute')
       or has_function_privilege('service_role', signature, 'execute')
       or (select prosecdef from pg_proc where oid = signature) then
      raise exception 'Unexpected privileges on %', signature;
    end if;
  end loop;

  for sample in
    select * from (values
      ('أرز بسمتي', 'ارز', true),
      ('ارز', 'أرز', true),
      ('إسكندرية', 'اسكندرية', true),
      ('آيس كريم', 'ايس كريم', true),
      ('فِرَاخ', 'فراخ', true),
      ('مكرونة', 'مَكْرُونَة', true),
      ('فراخ', 'فــــراخ', true),
      ('فــــراخ', 'فراخ', true),
      ('ٱلرَّحْمَٰن', 'الرحمن', true),
      (U&'  \0627\0653يس\00A0   كريم', E'  ايس\t  كريم ', true),
      ('Coffee 250g', 'COFFEE', true),
      ('Coffee 250g', '250', true),
      ('عرض ١٢٣', '١٢٣', true),
      ('خصم 10%', '%', true),
      ('خصم 10', '%', false),
      ('A_B', '_', true),
      ('AxB', '_', false),
      (E'A\\B', E'\\', true),
      ('AB', E'\\', false),
      (E'100%_\\', E'%_\\', true),
      ('مدرسة', 'مدرسه', false),
      ('على', 'علي', false)
    ) as cases(original, query_text, matches)
  loop
    if (private.makanak_name_key_v1(sample.original)
        ilike private.makanak_name_pattern_v1(sample.query_text) escape E'\\')
        is distinct from sample.matches then
      raise exception 'Search case failed for % / %', sample.original, sample.query_text;
    end if;
  end loop;

  if private.makanak_name_key_v1(null) is distinct from ''
     or private.makanak_name_key_v1(U&'Cafe\0301  250') is distinct from 'Café 250' then
    raise exception 'NULL or NFC normalization failed';
  end if;

  select shop_id into shop from public.products where is_visible
  group by shop_id order by count(*) desc, shop_id limit 1;
  foreach term in array array[null, '', '   ', 'ًَُِّْٰ', 'ــــ', ' ـَ  ُـ '] loop
    if private.makanak_name_pattern_v1(term) is not null
       or exists (select from public.makanak_search_shops_v1(term))
       or exists (select from public.makanak_search_products_v1(shop, term)) then
      raise exception 'Empty search pattern returned rows';
    end if;
  end loop;

  -- Compare the two RPCs with the caller's visible rows, including the original names.
  foreach term in array array['ارز', 'أرز', 'اسكندرية', 'ايس كريم', 'فراخ', 'مكرونة', 'coffee', '250', '%', '_', E'\\'] loop
    if exists (
      with expected as (
        select id, name from public.shops
        where is_visible and is_active
          and private.makanak_name_key_v1(name) ilike private.makanak_name_pattern_v1(term)
      ), actual as (
        select id, name from public.makanak_search_shops_v1(term)
      )
      (select * from expected except all select * from actual)
      union all
      (select * from actual except all select * from expected)
    ) then
      raise exception 'Shop results differ for %', term;
    end if;

    if exists (
      with expected as (
        select id, name from public.products
        where is_visible and shop_id = shop
          and private.makanak_name_key_v1(name) ilike private.makanak_name_pattern_v1(term)
      ), actual as (
        select id, name from public.makanak_search_products_v1(shop, term)
      )
      (select * from expected except all select * from actual)
      union all
      (select * from actual except all select * from expected)
    ) then
      raise exception 'Product results differ for %', term;
    end if;
  end loop;

  -- Compare the second page with the whole result ordered before the offset.
  if array(
    select id from public.makanak_search_products_v1(shop, 'أ')
    order by price asc, id asc limit 31 offset 30
  ) is distinct from array(
    select id from public.products
    where shop_id = shop and is_visible and private.makanak_name_key_v1(name) like '%ا%'
    order by price asc, id asc limit 31 offset 30
  ) or array(
    select id from public.makanak_search_products_v1(shop, 'إ')
    order by price desc, id asc limit 31 offset 30
  ) is distinct from array(
    select id from public.products
    where shop_id = shop and is_visible and private.makanak_name_key_v1(name) like '%ا%'
    order by price desc, id asc limit 31 offset 30
  ) then
    raise exception 'Product search ordering or pagination failed';
  end if;
end
$test$;

rollback;
