alter table public.business_loyalty_settings
  alter column is_enabled set default false;

update public.business_loyalty_settings
set is_enabled = false,
    points_per_currency = 0,
    redemption_value = 0,
    updated_at = now();

drop trigger if exists award_loyalty_points_after_order_completion on public.orders;
drop function if exists private.award_loyalty_points_on_order_completion();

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
  where address.id = p_address_id and address.user_id = v_user_id;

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
      and (
        cardinality(coalesce(z.neighborhoods, '{}'::text[])) = 0
        or exists (
          select 1 from unnest(z.neighborhoods) allowed(neighborhood)
          where lower(btrim(allowed.neighborhood)) = lower(btrim(v_address.neighborhood))
        )
      )
      and 2 * 6371 * asin(sqrt(least(1.0,
        power(sin(radians(v_address.latitude - b.delivery_latitude) / 2), 2)
        + cos(radians(v_address.latitude)) * cos(radians(b.delivery_latitude))
        * power(sin(radians(v_address.longitude - b.delivery_longitude) / 2), 2)
      ))) <= z.radius_km
  ) then
    raise exception 'Bu adres işletmenin teslimat bölgesinde bulunmuyor.' using errcode = '22023';
  end if;

  v_order_id := private.create_order_with_discounts_internal(
    p_business_id, 'delivery', v_address.recipient_name, v_address.phone,
    v_address.city, v_address.district,
    v_address.address_line || ', ' || v_address.neighborhood,
    p_customer_note, p_items, 0, p_coupon_code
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