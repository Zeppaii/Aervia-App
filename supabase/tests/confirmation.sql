-- Run only against a seeded, disposable local database as its test administrator.
-- Fixture data and all simulated transactions roll back together.
begin;
insert into auth.users(id) values
 ('20000000-0000-4000-8000-000000000001'),('20000000-0000-4000-8000-000000000002');
insert into public.bookings(id,user_id,trip_type,contact_email,contact_phone)
select ('30000000-0000-4000-8000-00000000000' || n)::uuid,
 ('20000000-0000-4000-8000-00000000000' || n)::uuid,
 case when n=1 then 'round_trip' else 'one_way' end::public.trip_type,
 'demo@example.test','000000000' from generate_series(1,2) n;
insert into public.booking_segments
select b.id, case when f.flight_number='AV101' then 1 else 2 end, f.id, o.id
from public.bookings b cross join public.flights f join public.fare_options o on o.flight_id=f.id and o.family='Light'
where b.id in ('30000000-0000-4000-8000-000000000001','30000000-0000-4000-8000-000000000002')
and (f.flight_number='AV101' or (b.trip_type='round_trip' and f.flight_number='AV102'));
insert into public.booking_passengers values
 ('30000000-0000-4000-8000-000000000001',1,'Demo One','1990-01-01'),
 ('30000000-0000-4000-8000-000000000001',2,'Demo Two','1991-01-01'),
 ('30000000-0000-4000-8000-000000000002',1,'Demo Three','1992-01-01');
insert into public.booking_seats(booking_id,flight_id,passenger_no,seat_number)
select booking_id,flight_id,1,'1A' from public.booking_segments
where booking_id in ('30000000-0000-4000-8000-000000000001','30000000-0000-4000-8000-000000000002');
insert into public.booking_baggage
select s.booking_id,s.flight_id,2,o.id from public.booking_segments s join public.baggage_options o using(flight_id)
where s.booking_id='30000000-0000-4000-8000-000000000001' and s.leg=2 and o.kilograms=10;

-- Inject a late failure in this rollback-only fixture, after claims and reference generation.
create function pg_temp.reject_test_receipt() returns trigger language plpgsql as $$
begin
 if new.request_id='60000000-0000-4000-8000-000000000001' then raise exception 'Fixture receipt failure'; end if;
 return new;
end $$;
create trigger reject_test_receipt before update of receipt on public.payment_attempts
 for each row execute function pg_temp.reject_test_receipt();
set local role authenticated;
select set_config('request.jwt.claim.sub','20000000-0000-4000-8000-000000000001',true);
do $$
declare
 b uuid := '30000000-0000-4000-8000-000000000001';
 k uuid := gen_random_uuid();
 good uuid := gen_random_uuid();
 total bigint := 4010000; -- 925000 x 4 + 80000 x 2 + 150000
begin
 if exists (select 1 from public.bookings where id = '30000000-0000-4000-8000-000000000002')
   or exists (select 1 from public.booking_passengers where full_name='Demo Three')
   then raise exception 'Owner isolation failed'; end if;
 if has_table_privilege(current_user,'public.bookings','update') then raise exception 'Direct mutation granted'; end if;
 begin
   perform public.confirm_demo_payment(b,k,1,true);
   raise exception 'Underpayment accepted';
 exception when raise_exception then if sqlerrm <> 'Price changed' then raise; end if;
 end;
 perform public.confirm_demo_payment(b,k,total,false);
 perform public.confirm_demo_payment(b,k,total,false);
 begin
   perform public.confirm_demo_payment(b,'60000000-0000-4000-8000-000000000001',total,true);
   raise exception 'Late failure ignored';
 exception when raise_exception then if sqlerrm <> 'Fixture receipt failure' then raise; end if;
 end;
 if (select count(*) from public.payment_attempts where booking_id=b)<>1 or
   exists(select from public.bookings where id=b and booking_reference is not null)
   then raise exception 'Partial confirmation survived rollback'; end if;
 if (select status from public.bookings where id=b) <> 'payment_failed' or exists
   (select 1 from public.booking_seats where booking_id=b and claimed) then raise exception 'Failure claimed seats'; end if;
 begin
   perform public.confirm_demo_payment(b,good,total,true,'wallet',7);
   raise exception 'Stale revision accepted';
 exception when raise_exception then if sqlerrm <> 'Draft changed' then raise; end if;
 end;
 perform public.confirm_demo_payment(b,good,total,true,'wallet',0);
 perform public.confirm_demo_payment(b,good,total,true,'wallet',0);
 if not exists(select from public.payment_attempts where request_id=good and receipt->>'method'='wallet'
   and receipt#>>'{legs,0,people,0,seat}'='1A' and receipt#>>'{legs,1,people,1,name}'='Demo Two'
   and receipt#>>'{legs,1,people,1,kg}'='10' and (receipt->>'total')::bigint=total
   and (receipt#>>'{price,base}')::bigint=3400000 and (receipt#>>'{price,fees}')::bigint=300000
   and (receipt#>>'{price,seats}')::bigint=160000 and (receipt#>>'{price,bags}')::bigint=150000
   and (receipt#>>'{legs,0,departUtc}')::timestamptz is not null
   and receipt->>'reference'=(select booking_reference from public.bookings where id=b)) then raise exception 'Invalid receipt'; end if;
 begin
   perform public.confirm_demo_payment(b,gen_random_uuid(),total,true);
   raise exception 'Closed draft confirmed twice';
 exception when raise_exception then if sqlerrm <> 'Booking is closed' then raise; end if;
 end;
 if (select count(*) from public.payment_attempts where booking_id=b) <> 2
   or (select count(*) from public.booking_seats where booking_id=b and claimed) <> 2
   or (select status from public.bookings where id=b) <> 'confirmed'
   then raise exception 'Retry or confirmation failed'; end if;
end $$;
select set_config('request.jwt.claim.sub','20000000-0000-4000-8000-000000000002',true);
do $$
begin
 if exists (select 1 from public.payment_attempts) then raise exception 'Payment isolation failed'; end if;
 begin
   perform public.confirm_demo_payment('30000000-0000-4000-8000-000000000002',gen_random_uuid(),1005000,true);
   raise exception 'Conflicting seat accepted';
 exception when raise_exception then if sqlerrm <> 'Seat unavailable' then raise; end if;
 end;
 if exists (select 1 from public.payment_attempts) then raise exception 'Conflict wrote an attempt'; end if;
end $$;
rollback;
