-- Run this in Supabase SQL Editor.
-- After running it, set one user's role to admin at the bottom of this file.

create extension if not exists "pgcrypto";

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  email text,
  full_name text,
  role text not null default 'user' check (role in ('user', 'admin')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.places (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  location text not null,
  image_url text not null,
  rating numeric(2, 1) not null default 4.5 check (rating >= 0 and rating <= 5),
  price integer not null default 0 check (price >= 0),
  description text not null default '',
  is_package boolean not null default false,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.places
add column if not exists gallery_images jsonb not null default '[]'::jsonb,
add column if not exists hotel_options jsonb not null default '[]'::jsonb,
add column if not exists flight_options jsonb not null default '[]'::jsonb,
add column if not exists taxi_options jsonb not null default '[]'::jsonb,
add column if not exists tour_options jsonb not null default '[]'::jsonb,
add column if not exists extra_services jsonb not null default '[]'::jsonb;

select pg_notify('pgrst', 'reload schema');

create unique index if not exists places_name_location_unique
on public.places (name, location);

create or replace function public.set_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists profiles_set_updated_at on public.profiles;
create trigger profiles_set_updated_at
before update on public.profiles
for each row execute function public.set_updated_at();

drop trigger if exists places_set_updated_at on public.places;
create trigger places_set_updated_at
before update on public.places
for each row execute function public.set_updated_at();

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.profiles (id, email, full_name)
  values (
    new.id,
    new.email,
    coalesce(new.raw_user_meta_data ->> 'full_name', new.raw_user_meta_data ->> 'name')
  )
  on conflict (id) do update
  set email = excluded.email,
      full_name = coalesce(excluded.full_name, public.profiles.full_name);
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
after insert on auth.users
for each row execute function public.handle_new_user();

create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.profiles
    where id = auth.uid()
      and (
        role = 'admin'
        or lower(coalesce(email, '')) = 'mehralfatima22@gmail.com'
      )
  );
$$;

alter table public.profiles enable row level security;
alter table public.places enable row level security;

drop policy if exists "Users can read own profile" on public.profiles;
create policy "Users can read own profile"
on public.profiles for select
to authenticated
using (id = auth.uid() or public.is_admin());

drop policy if exists "Admins can update profiles" on public.profiles;
create policy "Admins can update profiles"
on public.profiles for update
to authenticated
using (public.is_admin())
with check (public.is_admin());

drop policy if exists "Anyone can read active places" on public.places;
create policy "Anyone can read active places"
on public.places for select
to anon, authenticated
using (is_active = true or public.is_admin());

drop policy if exists "Admins can insert places" on public.places;
create policy "Admins can insert places"
on public.places for insert
to authenticated
with check (public.is_admin());

drop policy if exists "Admins can update places" on public.places;
create policy "Admins can update places"
on public.places for update
to authenticated
using (public.is_admin())
with check (public.is_admin());

drop policy if exists "Admins can delete places" on public.places;
create policy "Admins can delete places"
on public.places for delete
to authenticated
using (public.is_admin());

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

insert into public.places
  (name, location, image_url, rating, price, description, is_package)
values
  (
    'Niladri Reservoir',
    'Tekergat, Sunamgnj',
    'https://images.unsplash.com/photo-1500530855697-b586d89ba3ee?auto=format&fit=crop&w=900&q=80',
    4.7,
    459,
    'A peaceful waterside escape with green trails, clear air, and scenic sunset views.',
    false
  ),
  (
    'Darma Valley',
    'Darma, Nepal',
    'https://images.unsplash.com/photo-1507525428034-b723cf961d3e?auto=format&fit=crop&w=900&q=80',
    4.6,
    380,
    'A bright valley route made for slow walks, mountain views, and quiet mornings.',
    false
  ),
  (
    'Rangamati Lake',
    'Chittagong, Bangladesh',
    'https://images.unsplash.com/photo-1501785888041-af3ef285b470?auto=format&fit=crop&w=900&q=80',
    4.8,
    520,
    'A lake destination with boat rides, hill scenery, and local food stops.',
    false
  ),
  (
    'Maldives Escape',
    'Maldives',
    'https://images.unsplash.com/photo-1514282401047-d79a71a590e8?auto=format&fit=crop&w=900&q=80',
    4.9,
    899,
    'A beach package with resort stay, airport transfer, breakfast, and island hopping.',
    true
  ),
  (
    'Swiss Alps Tour',
    'Switzerland',
    'https://images.unsplash.com/photo-1531366936337-7c912a4589a7?auto=format&fit=crop&w=900&q=80',
    4.8,
    1299,
    'A mountain package with train rides, guided viewpoints, and cozy hotel stays.',
    true
  ),
  (
    'Bali Adventure',
    'Indonesia',
    'https://images.unsplash.com/photo-1537996194471-e657df975ab4?auto=format&fit=crop&w=900&q=80',
    4.7,
    749,
    'A tropical package with temple visits, waterfalls, rice terraces, and beach time.',
    true
  ),
  (
    'Dubai Weekend',
    'United Arab Emirates',
    'https://images.unsplash.com/photo-1512453979798-5ea266f8880c?auto=format&fit=crop&w=900&q=80',
    4.6,
    679,
    'A city break package with hotel stay, desert safari, shopping stops, and skyline views.',
    true
  )
on conflict (name, location) do nothing;

-- IMPORTANT:
-- 1. Sign up once in the app using your admin email.
-- 2. Replace the email below, uncomment it, and run it to make that user admin.
--
-- update public.profiles
-- set role = 'admin'
-- where email = 'mehralfatima22@gmail.com';
