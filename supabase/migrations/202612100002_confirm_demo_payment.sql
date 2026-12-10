begin;

-- Draft details are written by trusted routines only. Every draft writer
-- must lock the parent booking first, as this function does.
create function public.confirm_demo_payment(
  p_booking_id uuid, p_request_id uuid, p_expected_idr bigint, p_simulated_success boolean
) returns public.payment_attempts
language plpgsql security definer set search_path = '' as $$
declare
  booking public.bookings;
  attempt public.payment_attempts;
  outbound public.flights;
  inbound public.flights;
  passengers integer;
  total bigint;
begin
  select * into booking from public.bookings
    where id = p_booking_id and user_id = (select auth.uid()) for update;
  if not found then raise exception 'Booking unavailable'; end if;
  if p_request_id is null or p_expected_idr is null or p_simulated_success is null then
    raise exception 'Incomplete payment request';
  end if;
  select * into attempt from public.payment_attempts
    where booking_id = booking.id and request_id = p_request_id;
  if found then
    if attempt.succeeded <> p_simulated_success or attempt.amount_idr <> p_expected_idr then
      raise exception 'Retry parameters changed';
    end if;
    return attempt;
  end if;
  if booking.status not in ('draft','payment_failed','pending_payment') then
    raise exception 'Booking is closed';
  end if;
  if nullif(trim(booking.contact_email),'') is null or nullif(trim(booking.contact_phone),'') is null then
    raise exception 'Contact information required';
  end if;

  select count(*) into passengers from public.booking_passengers where booking_id = booking.id;
  if passengers not between 1 and 9 then raise exception 'Invalid passenger count'; end if;
  select f.* into outbound from public.booking_segments s join public.flights f on f.id = s.flight_id
    where s.booking_id = booking.id and s.leg = 1;
  select f.* into inbound from public.booking_segments s join public.flights f on f.id = s.flight_id
    where s.booking_id = booking.id and s.leg = 2;
  if outbound.id is null or not outbound.scheduled or outbound.departs_at <= now()
    or (booking.trip_type = 'round_trip') <> (inbound.id is not null)
    or (inbound.id is not null and (not inbound.scheduled or inbound.origin <> outbound.destination
      or inbound.destination <> outbound.origin or inbound.departs_at < outbound.arrives_at)) then
    raise exception 'Invalid itinerary';
  end if;

  -- All bookings acquire seat locks in the same order. The partial unique
  -- index is the final database invariant across simultaneous checkouts.
  perform i.flight_id from public.booking_seats s join public.seat_inventory i using (flight_id,seat_number)
    where s.booking_id = booking.id order by i.flight_id, i.seat_number for update of i;
  if exists (
    select 1 from public.booking_seats s join public.seat_inventory i using (flight_id,seat_number)
    join public.booking_segments seg using (booking_id,flight_id)
    join public.fare_options f on f.id = seg.fare_id
    where s.booking_id = booking.id and (i.blocked or i.cabin <> f.cabin or exists (
      select 1 from public.booking_seats other where other.flight_id = s.flight_id
        and other.seat_number = s.seat_number and other.claimed and other.booking_id <> booking.id))
  ) then raise exception 'Seat unavailable'; end if;

  select
    (select sum(f.fare_idr + f.fees_idr) * passengers from public.booking_segments s
       join public.fare_options f on f.id = s.fare_id where s.booking_id = booking.id)
    + coalesce((select sum(i.price_idr) from public.booking_seats s join public.seat_inventory i
       using (flight_id,seat_number) where s.booking_id = booking.id),0)
    + coalesce((select sum(o.price_idr) from public.booking_baggage b join public.baggage_options o
       on o.id = b.baggage_id where b.booking_id = booking.id),0)
    into total;
  if total <> p_expected_idr then raise exception 'Price changed'; end if;

  update public.bookings set status = 'pending_payment' where id = booking.id;
  insert into public.payment_attempts(booking_id, request_id, amount_idr, succeeded)
    values (booking.id, p_request_id, total, p_simulated_success) returning * into attempt;
  if p_simulated_success then
    update public.booking_seats set claimed = true where booking_id = booking.id;
    update public.bookings set status = 'confirmed', total_idr = total, confirmed_at = now(),
      booking_reference = 'AV-' || replace(gen_random_uuid()::text,'-','') where id = booking.id;
  else
    update public.bookings set status = 'payment_failed' where id = booking.id;
  end if;
  return attempt;
end $$;

revoke all on function public.confirm_demo_payment(uuid,uuid,bigint,boolean) from public, anon, authenticated;
grant execute on function public.confirm_demo_payment(uuid,uuid,bigint,boolean) to authenticated;
commit;
