begin;
alter table public.flights
  add column transit_airport text references public.airports(code),
  add column layover_minutes integer check (layover_minutes > 0),
  add column aircraft text,
  add constraint flight_transit_details check (
    (transit_airport is null or (stops > 0 and transit_airport not in (origin, destination)))
    and (layover_minutes is null or (transit_airport is not null and
      layover_minutes * interval '1 minute' < arrives_at - departs_at))
  );

-- All schedule dates and times below are evaluated in their airport's IANA zone.
create function public.search_demo_flights(p_origin text, p_destination text,
  p_start date, p_end date, p_cabin public.cabin_class)
returns setof jsonb language sql stable security invoker set search_path = '' as $$
  select jsonb_build_object(
    'id', f.id, 'code', a.code, 'airline', a.name, 'number', f.flight_number,
    'origin', f.origin, 'destination', f.destination, 'depart', f.departs_at,
    'arrive', f.arrives_at, 'depart_local', f.departs_at at time zone o.timezone,
    'arrive_local', f.arrives_at at time zone d.timezone, 'origin_zone', o.timezone,
    'destination_zone', d.timezone, 'stops', f.stops, 'via', f.transit_airport,
    'layover', f.layover_minutes, 'aircraft', f.aircraft, 'fares', prices.fares)
  from public.flights f join public.airlines a on a.code = f.airline_code
  join public.airports o on o.code = f.origin join public.airports d on d.code = f.destination
  cross join lateral (
    select jsonb_agg(jsonb_build_object('id', t.id, 'family', t.family,
      'total', t.fare_idr + t.fees_idr, 'benefits', t.benefits)
      order by t.fare_idr + t.fees_idr, t.id) as fares
    from public.fare_options t where t.flight_id = f.id and t.cabin = p_cabin
  ) prices
  where f.scheduled and prices.fares is not null
    and f.origin = p_origin and f.destination = p_destination
    and p_end between p_start and p_start + 6
    and f.departs_at >= (p_start::timestamp at time zone o.timezone)
    and f.departs_at < ((p_end + 1)::timestamp at time zone o.timezone)
    and f.departs_at > now()
  order by f.departs_at, f.id
$$;
revoke all on function public.search_demo_flights(text,text,date,date,public.cabin_class) from public, anon;
grant execute on function public.search_demo_flights(text,text,date,date,public.cabin_class) to authenticated;
commit;
