-- Repeatable local demo inventory. Stable flight IDs keep an existing itinerary's dates intact.
begin;
insert into public.airports values
  ('CGK','Soekarno-Hatta','Jakarta','ID','Asia/Jakarta'),
  ('DPS','I Gusti Ngurah Rai','Denpasar','ID','Asia/Makassar')
on conflict do nothing;
insert into public.airlines values ('AV','Aervia Demo Air') on conflict do nothing;
with routes(id, number, origin, destination, days_out) as (values
  ('10000000-0000-4000-8000-000000000001'::uuid,'AV101','CGK','DPS',7),
  ('10000000-0000-4000-8000-000000000002'::uuid,'AV102','DPS','CGK',10)
), schedule as (
  select r.*, ((current_date + r.days_out) + time '09:00') at time zone a.timezone as departure
  from routes r join public.airports a on a.code = r.origin
)
insert into public.flights(id,airline_code,flight_number,origin,destination,departs_at,arrives_at)
select id,'AV',number,origin,destination,departure,departure + interval '1 hour 50 minutes' from schedule
on conflict do nothing;

insert into public.fare_options(flight_id,family,cabin,fare_idr,fees_idr,benefits)
select f.id, p.family, 'economy', p.price, 75000, p.benefits
from public.flights f cross join (values ('Light',850000,array['Kabin 7 kg']),('Flex',1100000,array['Kabin 7 kg','Bagasi 15 kg'])) p(family,price,benefits)
where f.airline_code = 'AV' and f.flight_number in ('AV101','AV102')
on conflict do nothing;
insert into public.seat_inventory(flight_id,seat_number,cabin,price_idr,blocked)
select f.id, row_no::text || letter,'economy',
  case when row_no = 1 then 80000 else 25000 end, row_no = 3 and letter = 'B'
from public.flights f cross join generate_series(1,6) row_no
cross join unnest(array['A','B','C','D','E','F']) letter
where f.airline_code = 'AV' and f.flight_number in ('AV101','AV102')
on conflict do nothing;
insert into public.baggage_options(flight_id,kilograms,price_idr)
select f.id,b.kg,b.price from public.flights f cross join (values (10,150000),(20,250000)) b(kg,price)
where f.airline_code = 'AV' and f.flight_number in ('AV101','AV102')
on conflict do nothing;
commit;
