alter table public.businesses
  add column if not exists delivery_latitude double precision,
  add column if not exists delivery_longitude double precision;

alter table public.businesses
  drop constraint if exists businesses_delivery_coordinates_pair_check;

alter table public.businesses
  add constraint businesses_delivery_coordinates_pair_check
  check (
    (delivery_latitude is null and delivery_longitude is null)
    or (
      delivery_latitude between -90 and 90
      and delivery_longitude between -180 and 180
    )
  );

alter table public.delivery_zones
  add column if not exists radius_km numeric not null default 5;

alter table public.delivery_zones
  drop constraint if exists delivery_zones_radius_km_check;

alter table public.delivery_zones
  add constraint delivery_zones_radius_km_check
  check (radius_km >= 0.5 and radius_km <= 50);

update public.businesses set pickup_enabled = false where pickup_enabled is distinct from false;
alter table public.businesses alter column pickup_enabled set default false;

create unique index if not exists delivery_zones_business_city_district_unique_idx
  on public.delivery_zones (business_id, lower(btrim(city)), lower(btrim(district)));

create or replace function public.get_deliverable_business_ids(p_address_id uuid)
returns setof uuid
language sql
stable
security definer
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

create or replace function private.create_order_with_saved_address_internal(
  p_business_id uuid,
  p_fulfillment_type text,
  p_customer_name text,
  p_customer_phone text,
  p_delivery_city text,
  p_delivery_district text,
  p_delivery_address text,
  p_customer_note text,
  p_items jsonb,
  p_redeem_points integer,
  p_coupon_code text,
  p_address_id uuid
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_address public.customer_addresses%rowtype;
  v_order_id uuid;
begin
  if v_user_id is null then
    raise exception 'Giriş yapmalısın.' using errcode = '28000';
  end if;

  if p_fulfillment_type is distinct from 'delivery' then
    raise exception 'Wafflecım şu anda yalnızca adrese teslim sipariş kabul ediyor.' using errcode = '22023';
  end if;

  if p_address_id is null then
    raise exception 'Sipariş vermeden önce kayıtlı bir teslimat adresi seçmelisin.' using errcode = '22023';
  end if;

  select address.* into v_address
  from public.customer_addresses address
  where address.id = p_address_id
    and address.user_id = v_user_id;

  if not found then
    raise exception 'Seçilen kayıtlı adres bulunamadı.' using errcode = '22023';
  end if;

  if v_address.latitude is null
     or v_address.longitude is null
     or nullif(btrim(coalesce(v_address.neighborhood, '')), '') is null then
    raise exception 'Adresin mahalle ve harita konumu eksik. Adreslerini düzenleyip konum seçmelisin.' using errcode = '22023';
  end if;

  if not exists (
    select 1
    from public.businesses b
    join public.delivery_zones z on z.business_id = b.id
    where b.id = p_business_id
      and b.status = 'active'
      and b.delivery_enabled
      and b.delivery_latitude is not null
      and b.delivery_longitude is not null
      and z.is_active
      and lower(btrim(z.city)) = lower(btrim(v_address.city))
      and lower(btrim(z.district)) = lower(btrim(v_address.district))
      and cardinality(coalesce(z.neighborhoods, '{}'::text[])) > 0
      and exists (
        select 1
        from unnest(z.neighborhoods) allowed(neighborhood)
        where lower(btrim(allowed.neighborhood)) = lower(btrim(v_address.neighborhood))
      )
      and 2 * 6371 * asin(sqrt(least(1.0,
        power(sin(radians(v_address.latitude - b.delivery_latitude) / 2), 2)
        + cos(radians(v_address.latitude)) * cos(radians(b.delivery_latitude))
        * power(sin(radians(v_address.longitude - b.delivery_longitude) / 2), 2)
      ))) <= z.radius_km
  ) then
    raise exception 'Bu adres işletmenin mahalle ve kilometre sınırına göre teslimat bölgesinde bulunmuyor.' using errcode = '22023';
  end if;

  v_order_id := private.create_order_with_discounts_internal(
    p_business_id,
    'delivery',
    v_address.recipient_name,
    v_address.phone,
    v_address.city,
    v_address.district,
    v_address.address_line || ', ' || v_address.neighborhood,
    p_customer_note,
    p_items,
    coalesce(p_redeem_points, 0),
    p_coupon_code
  );

  update public.orders
  set delivery_address_id = v_address.id,
      delivery_neighborhood_snapshot = v_address.neighborhood,
      delivery_latitude = v_address.latitude,
      delivery_longitude = v_address.longitude,
      delivery_address_snapshot = v_address.address_line || ', '
        || v_address.neighborhood || ', ' || v_address.district || ', ' || v_address.city
  where id = v_order_id and customer_id = v_user_id;

  return v_order_id;
end;
$$;

revoke all on function private.create_order_with_saved_address_internal(
  uuid, text, text, text, text, text, text, text, jsonb, integer, text, uuid
) from public, anon;

grant usage on schema private to authenticated;
grant execute on function private.create_order_with_saved_address_internal(
  uuid, text, text, text, text, text, text, text, jsonb, integer, text, uuid
) to authenticated;
