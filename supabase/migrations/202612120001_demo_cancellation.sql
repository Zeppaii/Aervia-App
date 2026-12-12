begin;

alter table public.bookings add column cancelled_at timestamptz;
create table public.booking_cancellations (
  booking_id uuid primary key references public.bookings on delete cascade,
  request_id uuid not null,
  cancelled_at timestamptz not null
);
alter table public.booking_cancellations enable row level security;
revoke all on table public.booking_cancellations from public, anon, authenticated;
grant select on public.booking_cancellations to authenticated;
create policy cancellation_owner_read on public.booking_cancellations for select to authenticated
  using (exists (select 1 from public.bookings b where b.id=booking_id and b.user_id=(select auth.uid())));

create function public.cancel_demo_booking(p_booking_id uuid, p_reference text, p_request_id uuid)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
  b public.bookings%rowtype;
  happened timestamptz;
  ticket jsonb;
begin
  if auth.uid() is null or p_request_id is null then raise exception 'Session required'; end if;
  select * into b from public.bookings where id=p_booking_id and user_id=auth.uid() for update;
  if not found or b.booking_reference is null or b.booking_reference is distinct from p_reference then
    raise exception 'Booking unavailable';
  end if;

  select receipt into ticket from public.payment_attempts where booking_id=b.id and succeeded;
  if ticket is null then raise exception 'Booking not confirmed'; end if;
  if b.status='cancelled_demo' then
    if exists(select 1 from public.booking_cancellations where booking_id=b.id and request_id=p_request_id) then
      return ticket || jsonb_build_object('status',b.status,'cancelledAt',b.cancelled_at);
    end if;
    raise exception 'Already cancelled';
  end if;
  if b.status <> 'confirmed' then raise exception 'Booking not confirmed'; end if;

  perform f.id from public.booking_segments s join public.flights f on f.id=s.flight_id
    where s.booking_id=b.id order by f.id for share of f;
  if not found then raise exception 'Invalid itinerary'; end if;
  happened := clock_timestamp();
  if exists(select 1 from public.booking_segments s join public.flights f on f.id=s.flight_id
    where s.booking_id=b.id and f.departs_at<=happened) then raise exception 'Flight has departed'; end if;

  update public.bookings set status='cancelled_demo', cancelled_at=happened where id=b.id;
  update public.booking_seats set claimed=false where booking_id=b.id and claimed;
  insert into public.booking_cancellations values(b.id,p_request_id,happened);
  return ticket || jsonb_build_object('status','cancelled_demo','cancelledAt',happened);
end $$;
revoke all on function public.cancel_demo_booking(uuid,text,uuid) from public,anon,authenticated;
grant execute on function public.cancel_demo_booking(uuid,text,uuid) to authenticated;

create or replace function public.create_user_profile() returns trigger
language plpgsql security definer set search_path='' as $$
begin
  insert into public.profiles(id,display_name)
    values(new.id,nullif(left(trim(coalesce(new.raw_user_meta_data->>'full_name',new.raw_user_meta_data->>'name','')),80),''))
    on conflict(id) do nothing;
  return new;
end $$;
update public.profiles p set display_name=nullif(left(trim(coalesce(u.raw_user_meta_data->>'full_name',u.raw_user_meta_data->>'name','')),80),'')
  from auth.users u where p.id=u.id and p.display_name is null and
    coalesce(u.raw_user_meta_data->>'full_name',u.raw_user_meta_data->>'name','')<>'';
commit;
