-- Run this in Supabase SQL Editor to enable booking history and messages.

create table if not exists public.bookings (
  id text primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  user_email text not null default '',
  user_name text not null default 'Traveler',
  user_profile_image text not null default '',
  place_id uuid references public.places(id) on delete set null,
  place_name text not null,
  location text not null default '',
  start_date date not null,
  end_date date not null,
  days integer not null check (days > 0),
  total integer not null check (total >= 0),
  status text not null default 'confirmed',
  created_at timestamptz not null default now()
);

create index if not exists bookings_user_created_idx
on public.bookings (user_id, created_at desc);

create index if not exists bookings_user_end_idx
on public.bookings (user_id, end_date desc);

alter table public.bookings enable row level security;

drop policy if exists "Users and admins can read bookings" on public.bookings;
create policy "Users and admins can read bookings"
on public.bookings for select
to authenticated
using (user_id = auth.uid() or public.is_admin());

drop policy if exists "Users can create own bookings" on public.bookings;
create policy "Users can create own bookings"
on public.bookings for insert
to authenticated
with check (user_id = auth.uid());

create table if not exists public.booking_messages (
  id uuid primary key default gen_random_uuid(),
  booking_id text references public.bookings(id) on delete set null,
  place_id uuid references public.places(id) on delete set null,
  place_name text not null,
  location text not null default '',
  user_id uuid not null references auth.users(id) on delete cascade,
  user_email text not null default '',
  user_name text not null default 'Traveler',
  user_profile_image text not null default '',
  sender text not null check (sender in ('user', 'admin')),
  message text not null check (length(trim(message)) > 0),
  created_at timestamptz not null default now()
);

create index if not exists booking_messages_user_created_idx
on public.booking_messages (user_id, created_at desc);

create index if not exists booking_messages_booking_created_idx
on public.booking_messages (booking_id, created_at desc);

create index if not exists booking_messages_place_created_idx
on public.booking_messages (place_id, created_at desc);

alter table public.booking_messages enable row level security;

drop policy if exists "Users and admins can read booking messages" on public.booking_messages;
create policy "Users and admins can read booking messages"
on public.booking_messages for select
to authenticated
using (user_id = auth.uid() or public.is_admin());

drop policy if exists "Users can send booking messages" on public.booking_messages;
create policy "Users can send booking messages"
on public.booking_messages for insert
to authenticated
with check (
  (sender = 'user' and user_id = auth.uid())
  or
  (sender = 'admin' and public.is_admin())
);

create table if not exists public.tour_reviews (
  id uuid primary key default gen_random_uuid(),
  booking_id text not null references public.bookings(id) on delete cascade,
  place_id uuid not null references public.places(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  rating integer not null check (rating between 1 and 5),
  comment text not null default '',
  created_at timestamptz not null default now(),
  unique (booking_id),
  unique (booking_id, user_id)
);

create index if not exists tour_reviews_place_created_idx
on public.tour_reviews (place_id, created_at desc);

create index if not exists tour_reviews_user_created_idx
on public.tour_reviews (user_id, created_at desc);

alter table public.tour_reviews enable row level security;

drop policy if exists "Users and admins can read tour reviews" on public.tour_reviews;
create policy "Users and admins can read tour reviews"
on public.tour_reviews for select
to authenticated
using (user_id = auth.uid() or public.is_admin());

drop policy if exists "Users can review completed own bookings" on public.tour_reviews;
create policy "Users can review completed own bookings"
on public.tour_reviews for insert
to authenticated
with check (
  user_id = auth.uid()
  and exists (
    select 1
    from public.bookings b
    where b.id = booking_id
      and b.user_id = auth.uid()
      and b.place_id = place_id
      and b.end_date <= current_date
  )
);

create or replace function public.refresh_place_rating_from_reviews()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  target_place_id uuid;
begin
  target_place_id := coalesce(new.place_id, old.place_id);

  update public.places p
  set rating = coalesce(
    (
      select round(avg(r.rating)::numeric, 1)
      from public.tour_reviews r
      where r.place_id = target_place_id
    ),
    p.rating
  )
  where p.id = target_place_id;

  return coalesce(new, old);
end;
$$;

drop trigger if exists tour_reviews_refresh_place_rating on public.tour_reviews;
create trigger tour_reviews_refresh_place_rating
after insert or update or delete on public.tour_reviews
for each row execute function public.refresh_place_rating_from_reviews();

select pg_notify('pgrst', 'reload schema');

select table_name
from information_schema.tables
where table_schema = 'public'
  and table_name in ('bookings', 'booking_messages', 'tour_reviews')
order by table_name;
