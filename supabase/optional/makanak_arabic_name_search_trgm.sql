-- Optional staging benchmark only. Run offline as this build can block writes.
-- Requires pg_trgm in extensions. Do not enable it automatically.
-- Check the authenticated query plan before considering a production rollout.
begin;
set local lock_timeout = '2s';

create index makanak_products_visible_name_key_v1_trgm
  on public.products using gin (private.makanak_name_key_v1(name) extensions.gin_trgm_ops)
  where is_visible;

commit;

-- Remove this index before rolling back the functions if it was enabled.
-- drop index public.makanak_products_visible_name_key_v1_trgm;
