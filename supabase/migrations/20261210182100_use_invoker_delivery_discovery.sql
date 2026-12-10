create or replace function public.get_deliverable_business_ids(p_address_id uuid)
returns setof uuid
language sql
stable
security invoker
set search_path = ''
as $$
  select distinct b.id
  from public.customer_addresses a
  join public.delivery_zones z
    on z.is_active
   and lower(btrim(z.city)) = lower(btrim(a.city))
   and lower(btrim(z.district)) = lower(btrim(a.district))
   and cardinality(coalesce(z.neighborhoods, '{}'::text[])) > 0
   and exists (
     select 1
     from unnest(z.neighborhoods) allowed(neighborhood)
     where lower(btrim(allowed.neighborhood)) = lower(btrim(a.neighborhood))
   )
  join public.businesses b
    on b.id = z.business_id
   and b.status = 'active'
   and b.delivery_enabled
   and b.delivery_latitude is not null
   and b.delivery_longitude is not null
  where a.id = p_address_id
    and a.user_id = (select auth.uid())
    and a.latitude is not null
    and a.longitude is not null
    and 2 * 6371 * asin(sqrt(least(1.0,
      power(sin(radians(a.latitude - b.delivery_latitude) / 2), 2)
      + cos(radians(a.latitude)) * cos(radians(b.delivery_latitude))
      * power(sin(radians(a.longitude - b.delivery_longitude) / 2), 2)
    ))) <= z.radius_km;
$$;

revoke all on function public.get_deliverable_business_ids(uuid) from public, anon;
grant execute on function public.get_deliverable_business_ids(uuid) to authenticated;
