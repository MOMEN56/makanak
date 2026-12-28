begin;

-- Drop only the search functions. Never cascade into other database objects.
drop function if exists public.makanak_search_products_v1(uuid, text);
drop function if exists public.makanak_search_shops_v1(text);
drop function if exists private.makanak_name_pattern_v1(text);
drop function if exists private.makanak_name_key_v1(text);

notify pgrst, 'reload schema';

commit;
