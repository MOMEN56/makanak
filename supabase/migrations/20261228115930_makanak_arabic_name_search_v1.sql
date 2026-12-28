begin;

-- Requires the existing private schema and its authenticated USAGE grant.
create function private.makanak_name_key_v1(p_value text)
returns text
language sql immutable security invoker
set search_path = ''
as $$
  select btrim(regexp_replace(
    regexp_replace(
      translate(normalize(coalesce(p_value, ''), NFC), 'أإآٱـ', 'اااا') collate "C",
      U&'[\0610-\061A\064B-\065F\0670\06D6-\06DC\06DF-\06E4\06E7\06E8\06EA-\06ED\0897-\089F\08CA-\08E1\08E3-\08FF\+010EFD-\+010EFF]',
      '', 'g'
    ),
    U&'[[:space:]\0085\00A0\1680\2000-\200A\2028\2029\202F\205F\3000\FEFF]+',
    ' ', 'g'
  ));
$$;

create function private.makanak_name_pattern_v1(p_query text)
returns text
language sql immutable security invoker
set search_path = ''
as $$
  -- A blank key must yield NULL, since a pair of wildcards would match every row.
  select '%' || replace(replace(replace(
    nullif(private.makanak_name_key_v1(p_query), ''),
    E'\\', E'\\\\'), '%', E'\\%'), '_', E'\\_') || '%';
$$;

create function public.makanak_search_products_v1(p_shop_id uuid, p_query text)
returns setof public.products
language sql stable security invoker
set search_path = ''
as $$
  select p.*
  from public.products as p
  where p.shop_id = p_shop_id
    and p.is_visible
    and private.makanak_name_key_v1(p.name)
        ilike (select private.makanak_name_pattern_v1(p_query)) escape E'\\';
$$;

create function public.makanak_search_shops_v1(p_query text)
returns setof public.shops
language sql stable security invoker
set search_path = ''
as $$
  select s.*
  from public.shops as s
  where s.is_active and s.is_visible
    and private.makanak_name_key_v1(s.name)
        ilike (select private.makanak_name_pattern_v1(p_query)) escape E'\\';
$$;

-- Supabase can grant explicit function privileges in addition to PUBLIC.
revoke execute on function
  private.makanak_name_key_v1(text),
  private.makanak_name_pattern_v1(text),
  public.makanak_search_products_v1(uuid, text),
  public.makanak_search_shops_v1(text)
from public, anon, service_role;

grant execute on function
  private.makanak_name_key_v1(text),
  private.makanak_name_pattern_v1(text),
  public.makanak_search_products_v1(uuid, text),
  public.makanak_search_shops_v1(text)
to authenticated;

notify pgrst, 'reload schema';

commit;
