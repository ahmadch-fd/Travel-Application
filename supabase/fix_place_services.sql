-- Run this in Supabase SQL Editor if saving hotels/flights/taxis/tours
-- shows a schema cache or "services can save" error.

alter table public.places
add column if not exists gallery_images jsonb not null default '[]'::jsonb,
add column if not exists hotel_options jsonb not null default '[]'::jsonb,
add column if not exists flight_options jsonb not null default '[]'::jsonb,
add column if not exists taxi_options jsonb not null default '[]'::jsonb,
add column if not exists tour_options jsonb not null default '[]'::jsonb,
add column if not exists extra_services jsonb not null default '[]'::jsonb;

select pg_notify('pgrst', 'reload schema');

-- Create the public Storage bucket used by the Add Place image uploader.
insert into storage.buckets (id, name, public)
values ('place-images', 'place-images', true)
on conflict (id) do update set public = excluded.public;

drop policy if exists "Anyone can read place images" on storage.objects;
create policy "Anyone can read place images"
on storage.objects for select
to anon, authenticated
using (bucket_id = 'place-images');

drop policy if exists "Admins can upload place images" on storage.objects;
create policy "Admins can upload place images"
on storage.objects for insert
to authenticated
with check (bucket_id = 'place-images' and public.is_admin());

drop policy if exists "Admins can update place images" on storage.objects;
create policy "Admins can update place images"
on storage.objects for update
to authenticated
using (bucket_id = 'place-images' and public.is_admin())
with check (bucket_id = 'place-images' and public.is_admin());

drop policy if exists "Admins can delete place images" on storage.objects;
create policy "Admins can delete place images"
on storage.objects for delete
to authenticated
using (bucket_id = 'place-images' and public.is_admin());

-- Make sure your admin account is allowed by RLS.
-- Change this email if your admin sign-in email is different.
update public.profiles
set role = 'admin'
where lower(email) = 'mehralfatima22@gmail.com';

-- Verify the image/service columns exist. The result should list 6 rows.
select column_name, data_type
from information_schema.columns
where table_schema = 'public'
  and table_name = 'places'
  and column_name in (
    'gallery_images',
    'hotel_options',
    'flight_options',
    'taxi_options',
    'tour_options',
    'extra_services'
  )
order by column_name;

-- Verify the bucket exists. The result should show place-images.
select id, name, public
from storage.buckets
where id = 'place-images';
