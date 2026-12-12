begin;
insert into auth.users(id) values('21000000-0000-4000-8000-000000000001'),('21000000-0000-4000-8000-000000000002');
set local role authenticated;
select set_config('request.jwt.claim.sub','21000000-0000-4000-8000-000000000001',true);
do $$
declare
  draft_id uuid:=gen_random_uuid();
  day date:=(now() at time zone 'Asia/Jakarta')::date+2;
  a jsonb; b jsonb; bag uuid; total bigint; legs jsonb;
  people jsonb:='[{"name":"Demo Alpha","birth":"1990-01-01"},{"name":"Demo Beta","birth":"2010-03-12"}]';
begin
 select j into strict a from public.search_demo_flights('CGK','DPS',day,day,'economy') j where j->>'number'='AV207';
 select j into strict b from public.search_demo_flights('DPS','CGK',day+1,day+1,'economy') j where j->>'number'='AV208';
 select id into strict bag from public.baggage_options where flight_id=(a->>'id')::uuid and kilograms=10;
 if (select count(*) from public.booking_cabin((a->>'id')::uuid,'economy'))<>96 then raise exception 'Invalid cabin'; end if;
 legs:=jsonb_build_array(jsonb_build_object('flight',a->>'id','fare',a#>>'{fares,0,id}',
  'seats','[{"passenger":1,"number":"4A"}]'::jsonb,'bags',jsonb_build_array(jsonb_build_object('passenger',2,'option',bag))),
  jsonb_build_object('flight',b->>'id','fare',b#>>'{fares,0,id}','seats','[]'::jsonb,'bags','[]'::jsonb));
 total:=2*((a#>>'{fares,0,total}')::bigint+(b#>>'{fares,0,total}')::bigint)+80000+150000;
 perform public.save_booking_draft(draft_id,1,'qa@example.test','+628123456789',people,legs,total);
 perform public.save_booking_draft(draft_id,1,'qa@example.test','+628123456789',people,legs,total);
 if (select count(*) from public.booking_segments where booking_id=draft_id)<>2 or
 (select count(*) from public.booking_passengers where booking_id=draft_id)<>2 or
 exists(select from public.booking_seats where booking_id=draft_id and claimed) or
 not exists(select from public.bookings where id=draft_id and status='draft' and total_idr=total)
 then raise exception 'Draft mismatch';end if;
 begin
  perform public.save_booking_draft(draft_id,2,'qa@example.test','+628123456789',people,legs,total-1);
  raise exception 'Accepted wrong price';
 exception when raise_exception then if sqlerrm<>'Price changed' then raise;end if;end;
 begin
  perform public.save_booking_draft(draft_id,2,'qa@example.test','+628123456789',people,
   jsonb_set(legs,'{0,seats,0,number}','"6A"'),total);
  raise exception 'Accepted occupied seat';
 exception when raise_exception then if sqlerrm<>'Seat unavailable' then raise;end if;end;
 perform set_config('request.jwt.claim.sub','21000000-0000-4000-8000-000000000002',true);
 begin
  perform public.save_booking_draft(draft_id,3,'qa@example.test','+628123456789',people,legs,total);
  raise exception 'Accepted foreign draft';
 exception when raise_exception then if sqlerrm<>'Draft unavailable' then raise;end if;end;
end $$;
rollback;
