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

  if p_fulfillment_type = 'delivery' then
    if p_address_id is null then
      raise exception 'Sipariş vermeden önce kayıtlı bir teslimat adresi seçmelisin.' using errcode = '22023';
    end if;

    select address.* into v_address
    from public.customer_addresses address
    where address.id = p_address_id and address.user_id = v_user_id;

    if not found then
      raise exception 'Seçilen kayıtlı adres bulunamadı.' using errcode = '22023';
    end if;

    if v_address.latitude is null or v_address.longitude is null
       or nullif(btrim(coalesce(v_address.neighborhood, '')), '') is null then
      raise exception 'Adresin mahalle ve harita konumu eksik. Adreslerini düzenleyip konum seçmelisin.' using errcode = '22023';
    end if;

    if not exists (
      select 1 from public.delivery_zones zone
      where zone.business_id = p_business_id and zone.is_active
        and lower(btrim(zone.city)) = lower(btrim(v_address.city))
        and lower(btrim(zone.district)) = lower(btrim(v_address.district))
        and (
          cardinality(coalesce(zone.neighborhoods, '{}'::text[])) = 0
          or exists (
            select 1 from unnest(zone.neighborhoods) allowed(neighborhood)
            where lower(btrim(allowed.neighborhood)) = lower(btrim(v_address.neighborhood))
          )
        )
    ) then
      raise exception 'Bu adres işletmenin açık teslimat bölgelerinde bulunmuyor.' using errcode = '22023';
    end if;

    v_order_id := private.create_order_with_discounts_internal(
      p_business_id, p_fulfillment_type, v_address.recipient_name, v_address.phone,
      v_address.city, v_address.district,
      v_address.address_line || ', ' || v_address.neighborhood,
      p_customer_note, p_items, coalesce(p_redeem_points, 0), p_coupon_code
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
  end if;

  if p_address_id is not null then
    raise exception 'Gel-al siparişinde teslimat adresi gönderilemez.' using errcode = '22023';
  end if;

  return private.create_order_with_discounts_internal(
    p_business_id, p_fulfillment_type, p_customer_name, p_customer_phone,
    null, null, null, p_customer_note, p_items,
    coalesce(p_redeem_points, 0), p_coupon_code
  );
end;
$$;

revoke all on function private.create_order_with_saved_address_internal(
  uuid, text, text, text, text, text, text, text, jsonb, integer, text, uuid
) from public, anon;

grant usage on schema private to authenticated;
grant execute on function private.create_order_with_saved_address_internal(
  uuid, text, text, text, text, text, text, text, jsonb, integer, text, uuid
) to authenticated;

create or replace function public.create_order_with_discounts(
  p_business_id uuid,
  p_fulfillment_type text,
  p_customer_name text,
  p_customer_phone text,
  p_delivery_city text,
  p_delivery_district text,
  p_delivery_address text,
  p_customer_note text,
  p_items jsonb,
  p_redeem_points integer default 0,
  p_coupon_code text default null,
  p_address_id uuid default null
)
returns uuid
language sql
set search_path = ''
as $$
  select private.create_order_with_saved_address_internal(
    p_business_id, p_fulfillment_type, p_customer_name, p_customer_phone,
    p_delivery_city, p_delivery_district, p_delivery_address, p_customer_note,
    p_items, coalesce(p_redeem_points, 0), p_coupon_code, p_address_id
  );
$$;

revoke all on function public.create_order_with_discounts(
  uuid, text, text, text, text, text, text, text, jsonb, integer, text, uuid
) from public, anon;

grant execute on function public.create_order_with_discounts(
  uuid, text, text, text, text, text, text, text, jsonb, integer, text, uuid
) to authenticated;
