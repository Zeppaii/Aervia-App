begin;

create type public.booking_state as enum (
  'draft', 'pending_payment', 'payment_failed', 'confirmed', 'abandoned', 'cancelled_demo'
);
create type public.trip_type as enum ('one_way', 'round_trip');
create type public.cabin_class as enum ('economy', 'business');

create table public.profiles (
  id uuid primary key references auth.users on delete cascade,
  display_name text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.airports (
  code text primary key check (code ~ '^[A-Z]{3}$'),
  name text not null, city text not null, country_code text not null check (length(country_code) = 2),
  timezone text not null
);
create table public.airlines (
  code text primary key, name text not null
);
create table public.flights (
  id uuid primary key default gen_random_uuid(),
  airline_code text not null references public.airlines,
  flight_number text not null,
  origin text not null references public.airports,
  destination text not null references public.airports,
  departs_at timestamptz not null, arrives_at timestamptz not null,
  stops smallint not null default 0 check (stops >= 0),
  scheduled boolean not null default true,
  check (origin <> destination and arrives_at > departs_at),
  unique (airline_code, flight_number, departs_at)
);
create index flights_search on public.flights(origin, destination, departs_at);
create table public.fare_options (
  id uuid primary key default gen_random_uuid(),
  flight_id uuid not null references public.flights,
  family text not null, cabin public.cabin_class not null,
  fare_idr bigint not null check (fare_idr >= 0),
  fees_idr bigint not null default 0 check (fees_idr >= 0),
  benefits text[] not null default '{}',
  unique (flight_id, family, cabin), unique (flight_id, id)
);
create table public.seat_inventory (
  flight_id uuid not null references public.flights,
  seat_number text not null check (seat_number ~ '^[1-9][0-9]?[A-K]$'),
  cabin public.cabin_class not null,
  price_idr bigint not null check (price_idr >= 0),
  blocked boolean not null default false,
  primary key (flight_id, seat_number)
);
create table public.baggage_options (
  id uuid primary key default gen_random_uuid(),
  flight_id uuid not null references public.flights,
  kilograms smallint not null check (kilograms > 0),
  price_idr bigint not null check (price_idr >= 0),
  unique (flight_id, kilograms), unique (flight_id, id)
);
create table public.travellers (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles on delete cascade,
  full_name text not null check (length(trim(full_name)) > 0),
  birth_date date not null,
  created_at timestamptz not null default now()
);
create index travellers_owner on public.travellers(user_id);
create table public.bookings (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles on delete cascade,
  trip_type public.trip_type not null,
  status public.booking_state not null default 'draft',
  contact_email text, contact_phone text,
  booking_reference text unique,
  total_idr bigint check (total_idr >= 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  confirmed_at timestamptz,
  check ((status in ('confirmed','cancelled_demo')) = (confirmed_at is not null)),
  check ((confirmed_at is not null) = (booking_reference is not null)),
  check (confirmed_at is null or total_idr is not null)
);
create index bookings_owner on public.bookings(user_id, created_at desc);
create table public.booking_segments (
  booking_id uuid not null references public.bookings on delete cascade,
  leg smallint not null check (leg in (1,2)),
  flight_id uuid not null, fare_id uuid not null,
  primary key (booking_id, leg), unique (booking_id, flight_id),
  foreign key (flight_id, fare_id) references public.fare_options(flight_id, id)
);
create table public.booking_passengers (
  booking_id uuid not null references public.bookings on delete cascade,
  passenger_no smallint not null check (passenger_no between 1 and 9),
  full_name text not null check (length(trim(full_name)) > 0),
  birth_date date not null,
  primary key (booking_id, passenger_no)
);
create table public.booking_seats (
  booking_id uuid not null, flight_id uuid not null, passenger_no smallint not null,
  seat_number text not null,
  claimed boolean not null default false,
  primary key (booking_id, flight_id, passenger_no),
  unique (booking_id, flight_id, seat_number),
  foreign key (booking_id, flight_id) references public.booking_segments(booking_id, flight_id) on delete cascade,
  foreign key (booking_id, passenger_no) references public.booking_passengers on delete cascade,
  foreign key (flight_id, seat_number) references public.seat_inventory
);
create unique index one_confirmed_seat on public.booking_seats(flight_id, seat_number) where claimed;
create table public.booking_baggage (
  booking_id uuid not null, flight_id uuid not null, passenger_no smallint not null,
  baggage_id uuid not null,
  primary key (booking_id, flight_id, passenger_no),
  foreign key (booking_id, flight_id) references public.booking_segments(booking_id, flight_id) on delete cascade,
  foreign key (booking_id, passenger_no) references public.booking_passengers on delete cascade,
  foreign key (flight_id, baggage_id) references public.baggage_options(flight_id, id)
);
create table public.payment_attempts (
  booking_id uuid not null references public.bookings on delete cascade,
  request_id uuid not null, succeeded boolean not null,
  method text not null default 'simulation' check (method = 'simulation'),
  amount_idr bigint not null check (amount_idr >= 0),
  created_at timestamptz not null default now(),
  primary key (booking_id, request_id)
);
create unique index one_successful_attempt on public.payment_attempts(booking_id) where succeeded;
create table public.saved_flights (
  user_id uuid not null references public.profiles on delete cascade,
  flight_id uuid not null references public.flights,
  created_at timestamptz not null default now(),
  primary key (user_id, flight_id)
);
create table public.search_history (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles on delete cascade,
  origin text not null references public.airports, destination text not null references public.airports,
  departure_date date not null, return_date date,
  passenger_count smallint not null check (passenger_count between 1 and 9),
  cabin public.cabin_class not null,
  created_at timestamptz not null default now(),
  check (origin <> destination and (return_date is null or return_date >= departure_date))
);
create index recent_searches on public.search_history(user_id, created_at desc);

create function public.create_user_profile() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  insert into public.profiles(id) values (new.id);
  return new;
end $$;
revoke all on function public.create_user_profile() from public, anon, authenticated;
create trigger create_aervia_profile after insert on auth.users
for each row execute function public.create_user_profile();
insert into public.profiles(id) select id from auth.users on conflict do nothing;

create function public.touch_updated_at() returns trigger language plpgsql set search_path = '' as $$
begin
  new.updated_at := now();
  return new;
end $$;
create trigger profile_updated before update on public.profiles for each row execute function public.touch_updated_at();
create trigger booking_updated before update on public.bookings for each row execute function public.touch_updated_at();

-- Explicit grants also override broad Supabase default privileges.
do $$
declare t text;
begin
  foreach t in array array['profiles','airports','airlines','flights','fare_options','seat_inventory',
    'baggage_options','travellers','bookings','booking_segments','booking_passengers','booking_seats',
    'booking_baggage','payment_attempts','saved_flights','search_history'] loop
    execute format('alter table public.%I enable row level security',t);
    execute format('revoke all on public.%I from public, anon, authenticated',t);
    execute format('grant select on public.%I to authenticated',t);
  end loop;
  foreach t in array array['airports','airlines','flights','fare_options','seat_inventory','baggage_options'] loop
    execute format('create policy catalog_read on public.%I for select to authenticated using (true)',t);
  end loop;
  foreach t in array array['travellers','saved_flights','search_history'] loop
    execute format('grant insert, update, delete on public.%I to authenticated',t);
    execute format('create policy owner_access on public.%I to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()))',t);
  end loop;
  foreach t in array array['booking_segments','booking_passengers','booking_seats','booking_baggage','payment_attempts'] loop
    execute format('create policy booking_owner_read on public.%I for select to authenticated using (exists (select 1 from public.bookings b where b.id = booking_id and b.user_id = (select auth.uid())))',t);
  end loop;
end $$;
create policy bookings_owner_read on public.bookings for select to authenticated using (user_id = (select auth.uid()));
create policy profile_read on public.profiles for select to authenticated using (id = (select auth.uid()));
grant update(display_name) on public.profiles to authenticated;
create policy profile_update on public.profiles for update to authenticated
  using (id = (select auth.uid())) with check (id = (select auth.uid()));
commit;
