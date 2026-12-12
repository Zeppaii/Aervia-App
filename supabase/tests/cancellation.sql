-- Disposable database, following the committed two-owner confirmation race.
begin;
insert into auth.users(id,raw_user_meta_data) values('29000000-0000-4000-8000-000000000001','{"full_name":"Nadia Test"}');
do $$begin
 if not exists(select from public.profiles where id='29000000-0000-4000-8000-000000000001' and display_name='Nadia Test') then
 raise exception 'Signup profile missing';end if;
end $$;
create function pg_temp.expect_failure(b uuid, ref text, k uuid, expected text)
returns void language plpgsql as $$
begin
  perform public.cancel_demo_booking(b,ref,k);
  raise exception 'unexpected cancellation success';
exception when raise_exception then
  if sqlerrm <> expected then raise; end if;
end $$;
select id as booking, booking_reference as ref from public.bookings where trip_type='round_trip' \gset
set local role authenticated;
set local request.jwt.claim.sub='20000000-0000-4000-8000-000000000002';
select pg_temp.expect_failure(:'booking',:'ref',gen_random_uuid(),'Booking unavailable');
select pg_temp.expect_failure('30000000-0000-4000-8000-000000000002',null,gen_random_uuid(),'Booking unavailable');
set local request.jwt.claim.sub='20000000-0000-4000-8000-000000000001';
select pg_temp.expect_failure(:'booking','invalid',gen_random_uuid(),'Booking unavailable');
reset role;
savepoint departure;
update public.flights set departs_at=now()-interval '1 day'
where id in(select flight_id from public.booking_segments where booking_id=:'booking' and leg=1);
set local role authenticated;
select pg_temp.expect_failure(:'booking',:'ref',gen_random_uuid(),'Flight has departed');
reset role;
update public.flights set departs_at=now()-interval '2 days', arrives_at=now()-interval '1 day'
where id in(select flight_id from public.booking_segments where booking_id=:'booking');
set local role authenticated;
select pg_temp.expect_failure(:'booking',:'ref',gen_random_uuid(),'Flight has departed');
rollback to departure;
create function pg_temp.fail_event() returns trigger language plpgsql as $$
begin raise exception 'Late event failure'; end $$;
create trigger fail_event before insert on public.booking_cancellations for each row execute function pg_temp.fail_event();
set local role authenticated;
select pg_temp.expect_failure(:'booking',:'ref',gen_random_uuid(),'Late event failure');
do $$begin
 if (select count(*) from public.booking_seats where claimed)<>2
 or exists(select from public.booking_cancellations)
 or exists(select from public.bookings where status<>'confirmed' or cancelled_at is not null)
 or (select count(*) from public.payment_attempts where succeeded)<>1 then raise exception 'Partial cancellation'; end if;
 if has_table_privilege(current_user,'public.booking_cancellations','insert') or
 has_function_privilege('anon','public.cancel_demo_booking(uuid,text,uuid)','execute') then raise exception 'Cancellation grants';end if;
end $$;
rollback;
