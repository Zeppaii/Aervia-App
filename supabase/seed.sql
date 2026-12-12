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
-- The route templates mirror assets/demo/schedule.json. Date-based keys preserve
-- earlier seed runs and any references to their flights.
insert into public.airports values ('SUB','Juanda','Surabaya','ID','Asia/Jakarta'),
('KNO','Kualanamu','Medan','ID','Asia/Jakarta'),
('YIA','Yogyakarta International Airport','Yogyakarta','ID','Asia/Jakarta'),
('UPG','Sultan Hasanuddin','Makassar','ID','Asia/Makassar'),
('BPN','Sultan Aji Muhammad Sulaiman Sepinggan','Balikpapan','ID','Asia/Makassar'),
('LOP','Zainuddin Abdul Madjid','Lombok','ID','Asia/Makassar') on conflict do nothing;
create temporary table search_templates on commit drop as
select * from jsonb_to_recordset($schedule$[
{"code":"AV","airline":"Aervia Demo Air","number":"AV207","origin":"CGK","destination":"DPS","minute":435,"duration":115,"price":850000},
{"code":"NL","airline":"Nusa Lintas Indonesia","number":"NL341","origin":"CGK","destination":"DPS","minute":600,"duration":210,"price":635000,"via":"SUB","layover":55},
{"code":"SL","airline":"Selaras Air","number":"SL511","origin":"CGK","destination":"DPS","minute":815,"duration":105,"price":990000},
{"code":"AV","airline":"Aervia Demo Air","number":"AV209","origin":"CGK","destination":"DPS","minute":1080,"duration":120,"price":735000},
{"code":"AV","airline":"Aervia Demo Air","number":"AV208","origin":"DPS","destination":"CGK","minute":465,"duration":125,"price":810000},
{"code":"NL","airline":"Nusa Lintas Indonesia","number":"NL342","origin":"DPS","destination":"CGK","minute":790,"duration":225,"price":610000,"via":"SUB","layover":55},
{"code":"SL","airline":"Selaras Air","number":"SL512","origin":"DPS","destination":"CGK","minute":1020,"duration":110,"price":960000},
{"code":"AV","airline":"Aervia Demo Air","number":"AV210","origin":"DPS","destination":"CGK","minute":1170,"duration":120,"price":745000},
{"code":"NL","airline":"Nusa Lintas Indonesia","number":"NL125","origin":"CGK","destination":"SUB","minute":550,"duration":90,"price":565000},
{"code":"NL","airline":"Nusa Lintas Indonesia","number":"NL126","origin":"SUB","destination":"CGK","minute":980,"duration":95,"price":585000},
{"code":"SL","airline":"Selaras Air","number":"SL633","origin":"SUB","destination":"DPS","minute":720,"duration":55,"price":450000},
{"code":"SL","airline":"Selaras Air","number":"SL634","origin":"DPS","destination":"SUB","minute":915,"duration":65,"price":465000},
{"code":"AV","airline":"Aervia Demo Air","number":"AV710","origin":"CGK","destination":"KNO","minute":420,"duration":145,"price":965000},
{"code":"AV","airline":"Aervia Demo Air","number":"AV711","origin":"KNO","destination":"CGK","minute":720,"duration":150,"price":980000},
{"code":"AV","airline":"Aervia Demo Air","number":"AV712","origin":"CGK","destination":"YIA","minute":460,"duration":75,"price":535000},
{"code":"AV","airline":"Aervia Demo Air","number":"AV713","origin":"YIA","destination":"CGK","minute":760,"duration":80,"price":550000},
{"code":"AV","airline":"Aervia Demo Air","number":"AV714","origin":"CGK","destination":"UPG","minute":500,"duration":140,"price":925000},
{"code":"AV","airline":"Aervia Demo Air","number":"AV715","origin":"UPG","destination":"CGK","minute":800,"duration":145,"price":940000},
{"code":"AV","airline":"Aervia Demo Air","number":"AV716","origin":"CGK","destination":"BPN","minute":540,"duration":125,"price":895000},
{"code":"AV","airline":"Aervia Demo Air","number":"AV717","origin":"BPN","destination":"CGK","minute":840,"duration":130,"price":910000},
{"code":"AV","airline":"Aervia Demo Air","number":"AV718","origin":"CGK","destination":"LOP","minute":580,"duration":115,"price":745000},
{"code":"AV","airline":"Aervia Demo Air","number":"AV719","origin":"LOP","destination":"CGK","minute":880,"duration":120,"price":760000}
]$schedule$::jsonb) as t(code text, airline text, number text, origin text, destination text,
 minute integer, duration integer, price integer, via text, layover integer);
insert into public.airlines select distinct code, airline from search_templates on conflict do nothing;
create temporary table search_schedule on commit drop as
select t.*, md5('aervia-demo/' || t.number || '/' || to_char(day.d,'YYYY-MM-DD'))::uuid as id,
 (day.d + make_interval(mins => t.minute)) at time zone a.timezone as departure,
 t.price + (extract(isodow from day.d)::int % 3) * 25000 as base_price
from search_templates t join public.airports a on a.code=t.origin
cross join generate_series(0,27) as n(i)
cross join lateral (select (now() at time zone 'Asia/Jakarta')::date + n.i as d) day
where t.code <> 'SL' or extract(isodow from day.d) <> 7;
insert into public.flights(id,airline_code,flight_number,origin,destination,departs_at,arrives_at,stops,transit_airport,layover_minutes)
select id,code,number,origin,destination,departure,departure + make_interval(mins => duration),
 case when via is null then 0 else 1 end,via,layover from search_schedule
on conflict do nothing;
insert into public.fare_options(flight_id,family,cabin,fare_idr,fees_idr,benefits)
select s.id, p.family,p.cabin::public.cabin_class,s.base_price + p.extra,65000,p.benefits
from search_schedule s cross join (values
 ('Light','economy',0,array['Kabin 7 kg','Tanpa bagasi tercatat','Kursi standar termasuk']),
 ('Flex','economy',220000,array['Kabin 7 kg','Bagasi 15 kg','Kursi standar termasuk']),
 ('Business','business',920000,array['Kabin 10 kg','Bagasi 25 kg','Kursi standar termasuk'])
) p(family,cabin,extra,benefits)
on conflict (flight_id,family,cabin) do update set benefits=excluded.benefits;
insert into public.seat_inventory(flight_id,seat_number,cabin,price_idr,blocked,demo_occupied)
select s.id,r::text || l,
  (case when r<4 then 'business' else 'economy' end)::public.cabin_class,
  case when r in (1,4,5) then 80000 else 0 end,
  (r,l) in ((2,'D'),(6,'A'),(7,'C'),(9,'E'),(14,'F'),(16,'B')),
  (r,l) in ((2,'D'),(6,'A'),(9,'E'),(14,'F'))
from search_schedule s cross join generate_series(1,19) r
cross join unnest(array['A','B','C','D','E','F']) l
where r>=4 or l in ('A','C','D','F') on conflict do nothing;
insert into public.baggage_options(flight_id,kilograms,price_idr)
select s.id,b.kg,b.price from search_schedule s
cross join (values(10,150000),(20,250000)) b(kg,price) on conflict do nothing;
commit;
