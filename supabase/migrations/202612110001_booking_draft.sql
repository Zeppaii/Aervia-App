begin;
-- Demo seats already taken are blocked for the existing confirmation routine too.
alter table public.seat_inventory add column demo_occupied boolean not null default false
  check (not demo_occupied or blocked);
alter table public.bookings add column draft_revision integer not null default 0;

create function public.booking_cabin(p_flight uuid,p_cabin public.cabin_class)
returns table(seat_number text,price_idr bigint,blocked boolean,occupied boolean)
language sql stable security definer set search_path='' as $$
 select i.seat_number,i.price_idr,i.blocked,
   i.demo_occupied or exists(select 1 from public.booking_seats s
     where s.flight_id=i.flight_id and s.seat_number=i.seat_number and s.claimed)
 from public.seat_inventory i join public.flights f on f.id=i.flight_id
 where auth.uid() is not null and f.scheduled and i.flight_id=p_flight and i.cabin=p_cabin
$$;
revoke all on function public.booking_cabin(uuid,public.cabin_class) from public,anon;
grant execute on function public.booking_cabin(uuid,public.cabin_class) to authenticated;

create function public.save_booking_draft(p_id uuid,p_revision integer,p_email text,p_phone text,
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
 if not found or b.status <> 'draft' or b.draft_revision > p_revision then raise exception 'Draft unavailable'; end if;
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
 update public.bookings set trip_type=trip,contact_email=trim(p_email),contact_phone=p_phone,
   total_idr=total,draft_revision=p_revision where id=p_id;
 return p_id;
end $$;
revoke all on function public.save_booking_draft(uuid,integer,text,text,jsonb,jsonb,bigint) from public,anon;
grant execute on function public.save_booking_draft(uuid,integer,text,text,jsonb,jsonb,bigint) to authenticated;
commit;
