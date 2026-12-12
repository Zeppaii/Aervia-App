begin;
alter table public.payment_attempts add column receipt jsonb;
alter table public.payment_attempts drop constraint payment_attempts_method_check;
alter table public.payment_attempts add check(method in ('simulation','qris','virtualAccount','wallet','card'));

-- Only a trusted transaction or the migration can materialize a receipt.
create function public.demo_ticket_snapshot(b public.bookings, channel text) returns jsonb
language sql stable set search_path='' as $$
 select jsonb_build_object('id',b.id,'reference',b.booking_reference,'confirmed',b.confirmed_at,
   'local',false,'total',b.total_idr,'method',channel,
   'legs',(select jsonb_agg(jsonb_build_object(
     'flight',f.id,'airline',a.name,'number',f.flight_number,'origin',f.origin,'destination',f.destination,
     'depart',f.departs_at at time zone src.timezone,'arrive',f.arrives_at at time zone dst.timezone,
     'originZone',src.timezone,'destinationZone',dst.timezone,
     'minutes',floor(extract(epoch from f.arrives_at-f.departs_at)/60)::int,
     'stops',f.stops,'cabin',o.cabin,'family',o.family,'benefits',o.benefits,
     'people',(select jsonb_agg(jsonb_build_object('name',p.full_name,'seat',s.seat_number,'kg',coalesce(bag.kilograms,0)) order by p.passenger_no)
       from public.booking_passengers p left join public.booking_seats s on s.booking_id=p.booking_id and s.flight_id=f.id and s.passenger_no=p.passenger_no
       left join public.booking_baggage x on x.booking_id=p.booking_id and x.flight_id=f.id and x.passenger_no=p.passenger_no
       left join public.baggage_options bag on bag.id=x.baggage_id where p.booking_id=b.id)
   ) order by seg.leg) from public.booking_segments seg join public.flights f on f.id=seg.flight_id
   join public.airlines a on a.code=f.airline_code join public.airports src on src.code=f.origin
   join public.airports dst on dst.code=f.destination join public.fare_options o on o.id=seg.fare_id where seg.booking_id=b.id))
$$;
revoke all on function public.demo_ticket_snapshot(public.bookings,text) from public,anon,authenticated;
update public.payment_attempts p set receipt=public.demo_ticket_snapshot(b,p.method)
 from public.bookings b where b.id=p.booking_id and p.succeeded and b.status='confirmed';

drop function public.confirm_demo_payment(uuid,uuid,bigint,boolean);

-- Draft details are written by trusted routines only. Every draft writer
-- must lock the parent booking first, as this function does.
create function public.confirm_demo_payment(
  p_booking_id uuid, p_request_id uuid, p_expected_idr bigint, p_simulated_success boolean, p_method text default 'simulation', p_revision integer default null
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
    if attempt.method is distinct from p_method or attempt.succeeded <> p_simulated_success or attempt.amount_idr <> p_expected_idr then
      raise exception 'Retry parameters changed';
    end if;
    return attempt;
  end if;
  if booking.status not in ('draft','payment_failed','pending_payment') then
    raise exception 'Booking is closed';
  end if;
  if p_method is null or p_method not in ('simulation','qris','virtualAccount','wallet','card') then raise exception 'Invalid method'; end if;
  if booking.draft_revision <> coalesce(p_revision,0) then raise exception 'Draft changed'; end if;
  if coalesce(booking.contact_email,'') !~ '^[^[:space:]@]+@[^[:space:]@]+[.][^[:space:]@]+$'
    or coalesce(booking.contact_phone,'') !~ '^[+]?[0-9]{7,15}$' then
    raise exception 'Contact information required';
  end if;

  select count(*) into passengers from public.booking_passengers where booking_id = booking.id;
  if passengers not between 1 and 9 then raise exception 'Invalid passenger count'; end if;
  if exists (select from public.booking_passengers where booking_id=booking.id and
    (length(trim(full_name))<2 or birth_date not between date '1900-01-01' and current_date)) then raise exception 'Invalid passenger details'; end if;
  perform f.id from public.booking_segments s join public.flights f on f.id=s.flight_id
    join public.fare_options o on o.id=s.fare_id where s.booking_id=booking.id order by f.id for share of f,o;
  perform o.id from public.booking_baggage x join public.baggage_options o on o.id=x.baggage_id
    where x.booking_id=booking.id order by o.id for share of o;
  select f.* into outbound from public.booking_segments s join public.flights f on f.id = s.flight_id
    where s.booking_id = booking.id and s.leg = 1;
  select f.* into inbound from public.booking_segments s join public.flights f on f.id = s.flight_id
    where s.booking_id = booking.id and s.leg = 2;
  if outbound.id is null or not outbound.scheduled or outbound.departs_at <= now()
    or (select count(distinct o.cabin) from public.booking_segments s join public.fare_options o
         on o.id=s.fare_id where s.booking_id=booking.id) <> 1
    or (booking.trip_type = 'round_trip') <> (inbound.id is not null)
    or (inbound.id is not null and (not inbound.scheduled or inbound.origin <> outbound.destination
      or inbound.destination <> outbound.origin or inbound.departs_at <= outbound.arrives_at)) then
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
  if total <> p_expected_idr or (booking.total_idr is not null and total <> booking.total_idr)
    then raise exception 'Price changed'; end if;

  update public.bookings set status = 'pending_payment' where id = booking.id;
  insert into public.payment_attempts(booking_id, request_id, amount_idr, succeeded,method)
    values (booking.id, p_request_id, total, p_simulated_success,p_method) returning * into attempt;
  if p_simulated_success then
    update public.booking_seats set claimed = true where booking_id = booking.id;
    update public.bookings set status = 'confirmed', total_idr = total, confirmed_at = now(),
      booking_reference = 'AV-' || upper(substr(replace(gen_random_uuid()::text,'-',''),1,16))
      where id = booking.id returning * into booking;
    update public.payment_attempts set receipt=public.demo_ticket_snapshot(booking,p_method)
      where booking_id=booking.id and request_id=p_request_id returning * into attempt;
  else
    update public.bookings set status = 'payment_failed' where id = booking.id;
  end if;
  return attempt;
end $$;

revoke all on function public.confirm_demo_payment(uuid,uuid,bigint,boolean,text,integer) from public, anon, authenticated;
grant execute on function public.confirm_demo_payment(uuid,uuid,bigint,boolean,text,integer) to authenticated;

create or replace function public.save_booking_draft(p_id uuid,p_revision integer,p_email text,p_phone text,
  p_passengers jsonb,p_segments jsonb,p_expected bigint)
returns uuid language plpgsql security definer set search_path='' as $$
declare
  owner_id uuid := auth.uid();
  b public.bookings;
  n integer:=jsonb_array_length(p_passengers);
  legs integer:=jsonb_array_length(p_segments);
  trip public.trip_type;
  seg jsonb;
  f public.flights;
  outbound public.flights;
  fare public.fare_options;
  cabin public.cabin_class;
  total bigint:=0;
  extra jsonb;
  seat public.seat_inventory;
  bag public.baggage_options;
  leg_no integer:=0;
begin
 if owner_id is null or p_id is null or p_revision is null or p_revision < 1 or
   p_expected is null or n is null or n not between 1 and 9 or legs is null or legs not between 1 and 2
   or coalesce(trim(p_email),'') !~ '^[^[:space:]@]+@[^[:space:]@]+[.][^[:space:]@]+$'
   or coalesce(p_phone,'') !~ '^[+]?[0-9]{7,15}$'
 then raise exception 'Invalid draft'; end if;
 trip := case when legs=2 then 'round_trip' else 'one_way' end;
 insert into public.bookings(id,user_id,trip_type) values(p_id,owner_id,trip) on conflict do nothing;
 select * into b from public.bookings where id=p_id and user_id=owner_id for update;
 if not found or b.status not in ('draft','payment_failed') or b.draft_revision > p_revision then raise exception 'Draft unavailable'; end if;
 -- Cascades remove this editable draft's previous optional selections.
 delete from public.booking_segments where booking_id=p_id;
 delete from public.booking_passengers where booking_id=p_id;
 if exists(select from jsonb_array_elements(p_passengers) p where length(trim(coalesce(p->>'name',''))) < 2
   or (p->>'birth') is null or (p->>'birth')::date not between date '1900-01-01' and current_date)
 then raise exception 'Invalid passenger'; end if;
 insert into public.booking_passengers(booking_id,passenger_no,full_name,birth_date)
 select p_id,i,trim(p->>'name'),(p->>'birth')::date from jsonb_array_elements(p_passengers) with ordinality as v(p,i);
 for seg in select value from jsonb_array_elements(p_segments) loop
   leg_no:=leg_no+1;
   select * into f from public.flights where id=(seg->>'flight')::uuid and scheduled and departs_at>now();
   if not found then raise exception 'Flight unavailable'; end if;
   select * into fare from public.fare_options where flight_id=f.id and id=(seg->>'fare')::uuid;
   if not found then raise exception 'Fare unavailable'; end if;
   if leg_no=1 then outbound:=f; cabin:=fare.cabin;
   elsif f.origin<>outbound.destination or f.destination<>outbound.origin or
     f.departs_at<=outbound.arrives_at or fare.cabin<>cabin then raise exception 'Invalid return'; end if;
   total:=total+n*(fare.fare_idr+fare.fees_idr);
   insert into public.booking_segments values(p_id,leg_no,f.id,fare.id);
   for extra in select value from jsonb_array_elements(seg->'seats') order by value->>'number' loop
     select * into seat from public.seat_inventory where flight_id=f.id and seat_number=extra->>'number'
       and public.seat_inventory.cabin=fare.cabin and not blocked for share;
     if not found or exists(select from public.booking_seats s where s.flight_id=f.id
       and s.seat_number=seat.seat_number and s.claimed) then raise exception 'Seat unavailable'; end if;
     insert into public.booking_seats(booking_id,flight_id,passenger_no,seat_number)
       values(p_id,f.id,(extra->>'passenger')::int,seat.seat_number);
     total:=total+seat.price_idr;
   end loop;
   for extra in select value from jsonb_array_elements(seg->'bags') loop
     select * into bag from public.baggage_options where flight_id=f.id and id=(extra->>'option')::uuid;
     if not found then raise exception 'Bag unavailable'; end if;
     insert into public.booking_baggage values(p_id,f.id,(extra->>'passenger')::int,bag.id);
     total:=total+bag.price_idr;
   end loop;
 end loop;
 if total<>p_expected then raise exception 'Price changed'; end if;
 update public.bookings set status='draft',trip_type=trip,contact_email=trim(p_email),contact_phone=p_phone,
   total_idr=total,draft_revision=p_revision where id=p_id;
 return p_id;
end $$;

commit;
