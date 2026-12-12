begin;

alter table public.saved_flights add column cabin public.cabin_class not null default 'economy';
alter table public.saved_flights drop constraint saved_flights_pkey;
alter table public.saved_flights add primary key(user_id,flight_id,cabin);
create view public.saved_flight_routes with (security_invoker=true) as
select s.user_id,s.flight_id,s.cabin,s.created_at,f.origin,f.destination,
       f.flight_number as number,a.name as airline,f.departs_at,
       (f.departs_at at time zone origin.timezone)::date as day
from public.saved_flights s join public.flights f on f.id=s.flight_id
join public.airlines a on a.code=f.airline_code join public.airports origin on origin.code=f.origin;
revoke all on public.saved_flight_routes from public,anon,authenticated;
grant select on public.saved_flight_routes to authenticated;

-- Preserve the Phase 06 itinerary projection; freeze item prices while the confirmation holds its locks.
alter function public.demo_ticket_snapshot(public.bookings,text) rename to demo_ticket_core;
create function public.demo_ticket_snapshot(b public.bookings, channel text) returns jsonb
language sql stable set search_path='' as $$
 with party as (select count(*) n from public.booking_passengers where booking_id=b.id),
 fares as (select sum(o.fare_idr)*party.n base,sum(o.fees_idr)*party.n fees
   from public.booking_segments s join public.fare_options o on o.id=s.fare_id cross join party
   where s.booking_id=b.id group by party.n),
 extras as (select
   (select coalesce(sum(i.price_idr),0) from public.booking_seats s join public.seat_inventory i using(flight_id,seat_number) where booking_id=b.id) seats,
   (select coalesce(sum(o.price_idr),0) from public.booking_baggage x join public.baggage_options o on o.id=x.baggage_id where booking_id=b.id) bags),
 core as (select public.demo_ticket_core(b,channel) j)
 select j || jsonb_build_object('price',jsonb_build_object('base',base,'fees',fees,'seats',seats,'bags',bags),
   'legs',(select jsonb_agg(l || jsonb_build_object('departUtc',f.departs_at,'arriveUtc',f.arrives_at) order by idx)
     from jsonb_array_elements(j->'legs') with ordinality parts(l,idx) join public.flights f on f.id=(l->>'flight')::uuid))
 from core,fares,extras;
$$;
revoke all on function public.demo_ticket_snapshot(public.bookings,text) from public,anon,authenticated;
commit;
