-- Run this in Supabase SQL Editor if saving place images shows:
-- "Run supabase/fix_place_services.sql in Supabase, then save again."

alter table public.places
add column if not exists gallery_images jsonb not null default '[]'::jsonb;

select pg_notify('pgrst', 'reload schema');

select column_name, data_type
from information_schema.columns
where table_schema = 'public'
  and table_name = 'places'
  and column_name = 'gallery_images';
