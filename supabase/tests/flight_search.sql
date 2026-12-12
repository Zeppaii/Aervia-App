-- Run against an isolated, freshly seeded database.
begin;
set local role authenticated;
do $$
declare
 d date := (now() at time zone 'Asia/Jakarta')::date + 2;
 leg jsonb; biz jsonb; n integer; airport text;
begin
 select j into strict leg from public.search_demo_flights('CGK','DPS',d,d,'economy') j where j->>'number' = 'NL341';
 select j into strict biz from public.search_demo_flights('CGK','DPS',d,d,'business') j where j->>'number' = 'NL341';
 if leg->>'via' <> 'SUB' or (leg->>'layover')::int <> 55 or
   (leg->>'depart_local')::timestamp <> d + time '10:00' or
   (leg->>'arrive_local')::timestamp <> d + time '14:30' or
   (leg#>>'{fares,0,total}')::int <> 700000 + (extract(isodow from d)::int % 3)*25000 or
   (biz#>>'{fares,0,total}')::int <> (leg#>>'{fares,0,total}')::int + 920000 or
   jsonb_array_length(leg->'fares') <> 2 then raise exception 'schedule or per-cabin fare mismatch'; end if;
 foreach airport in array array['KNO','YIA','UPG','BPN','LOP'] loop
   if not exists(select from public.search_demo_flights('CGK',airport,d,d,'economy')) or
      not exists(select from public.search_demo_flights(airport,'CGK',d,d,'business')) then
     raise exception 'missing seeded round trip to %', airport;
   end if;
 end loop;
 select count(*) into n from public.search_demo_flights('DPS','CGK',d,d+2,'economy') j
 where j->>'number' = 'AV208' and j->>'origin' = 'DPS';
 if n <> 3 then raise exception 'return schedule mismatch'; end if;
 if exists(select from public.search_demo_flights('CGK','DPS',d,d+7,'economy')) or
 exists(select from public.search_demo_flights('CGK','DPS',d+35,d+35,'economy')) then raise exception 'window mismatch'; end if;
 if has_function_privilege('anon','public.search_demo_flights(text,text,date,date,public.cabin_class)','EXECUTE') then
 raise exception 'unexpected anonymous catalogue access'; end if;
end $$;
rollback;
