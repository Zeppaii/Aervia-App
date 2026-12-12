begin;
insert into auth.users(id) values ('27000000-0000-4000-8000-000000000001'),('27000000-0000-4000-8000-000000000002');
set local role authenticated;
select set_config('request.jwt.claim.sub','27000000-0000-4000-8000-000000000001',true);
do $$
declare f uuid; owner_id uuid:=auth.uid();
begin
 select id into strict f from public.flights order by departs_at limit 1;
 insert into public.saved_flights(user_id,flight_id,cabin) values(owner_id,f,'economy'),(owner_id,f,'business');
 insert into public.saved_flights(user_id,flight_id,cabin) values(owner_id,f,'economy') on conflict do nothing;
 if (select count(*) from public.saved_flight_routes)<>2 then raise exception 'Saved duplicate or cabin mismatch';end if;
 insert into public.travellers(user_id,full_name,birth_date) values(owner_id,'Demo Satu','1990-01-02');
 update public.travellers set full_name='Demo Edit' where user_id=owner_id;
 update public.profiles set display_name='Pemilik' where id=owner_id;
 if has_column_privilege(current_user,'public.profiles','id','UPDATE') or not has_column_privilege(current_user,'public.profiles','display_name','UPDATE') then raise exception 'Incorrect profile grants';end if;
 perform set_config('request.jwt.claim.sub','27000000-0000-4000-8000-000000000002',true);
 if exists(select from public.saved_flight_routes) or exists(select from public.travellers) or exists(select from public.profiles where id=owner_id) then raise exception 'Cross-owner read'; end if;
 delete from public.travellers where user_id=owner_id;
 if found then raise exception 'Cross-owner deletion';end if;
 begin
   insert into public.saved_flights(user_id,flight_id,cabin) values(owner_id,f,'economy');
   raise exception 'Foreign save accepted';
 exception when insufficient_privilege then null;end;
 update public.profiles set display_name='Wrong owner' where id=owner_id;
 if found then raise exception 'Cross-owner update';end if;
 perform set_config('request.jwt.claim.sub',owner_id::text,true);
 if not exists(select from public.travellers where full_name='Demo Edit') then raise exception 'Traveller lost';end if;
 delete from public.saved_flights where user_id=owner_id and flight_id=f and cabin='economy';
 if (select count(*) from public.saved_flight_routes)<>1 then raise exception 'Unsave removed wrong options';end if;
 delete from public.travellers where user_id=owner_id;
 if exists(select from public.travellers) then raise exception 'Traveller not deleted';end if;
end $$;
rollback;
