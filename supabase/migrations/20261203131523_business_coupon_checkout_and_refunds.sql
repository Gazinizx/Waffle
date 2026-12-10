alter table public.coupons
  add column if not exists usage_count integer not null default 0;

alter table public.orders
  add column if not exists coupon_id uuid references public.coupons(id) on delete set null,
  add column if not exists coupon_code_snapshot text,
  add column if not exists coupon_discount numeric not null default 0;

do $migration$
begin
  if not exists (
    select 1 from pg_constraint
    where conrelid = 'public.coupons'::regclass
      and conname = 'coupons_usage_count_nonnegative'
  ) then
    alter table public.coupons
      add constraint coupons_usage_count_nonnegative
      check (usage_count >= 0);
  end if;

  if not exists (
    select 1 from pg_constraint
    where conrelid = 'public.orders'::regclass
      and conname = 'orders_coupon_discount_valid'
  ) then
    alter table public.orders
      add constraint orders_coupon_discount_valid
      check (coupon_discount >= 0 and coupon_discount <= subtotal - loyalty_discount);
  end if;
end;
$migration$;

create or replace function private.create_order_with_discounts_internal(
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
  p_coupon_code text
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_order_id uuid;
  v_coupon_id uuid;
  v_coupon_type text;
  v_coupon_value numeric;
  v_coupon_minimum numeric;
  v_usage_limit integer;
  v_usage_count integer;
  v_subtotal numeric;
  v_loyalty_discount numeric;
  v_remaining_subtotal numeric;
  v_coupon_discount numeric;
  v_code text;
begin
  v_order_id := private.create_order_with_loyalty_internal(
    p_business_id,
    p_fulfillment_type,
    p_customer_name,
    p_customer_phone,
    p_delivery_city,
    p_delivery_district,
    p_delivery_address,
    p_customer_note,
    p_items,
    coalesce(p_redeem_points, 0)
  );

  v_code := upper(btrim(coalesce(p_coupon_code, '')));
  if v_code = '' then
    return v_order_id;
  end if;

  select
    coupon.id,
    coupon.discount_type,
    coupon.discount_value,
    coupon.minimum_order,
    coupon.usage_limit,
    coupon.usage_count,
    coupon.code
  into
    v_coupon_id,
    v_coupon_type,
    v_coupon_value,
    v_coupon_minimum,
    v_usage_limit,
    v_usage_count,
    v_code
  from public.coupons coupon
  where coupon.business_id = p_business_id
    and upper(coupon.code) = upper(btrim(p_coupon_code))
    and coupon.is_active
    and (coupon.starts_at is null or coupon.starts_at <= now())
    and (coupon.ends_at is null or coupon.ends_at > now())
  for update;

  if not found then
    raise exception 'Kupon kodu geçersiz veya kullanım süresi dolmuş.' using errcode = '22023';
  end if;

  if v_usage_limit is not null and v_usage_count >= v_usage_limit then
    raise exception 'Kuponun kullanım hakkı dolmuş.' using errcode = '22023';
  end if;

  select orders.subtotal, orders.loyalty_discount
    into v_subtotal, v_loyalty_discount
  from public.orders
  where orders.id = v_order_id;

  if v_subtotal < v_coupon_minimum then
    raise exception 'Kupon için minimum sepet tutarı sağlanmıyor.' using errcode = '22023';
  end if;

  v_remaining_subtotal := greatest(v_subtotal - v_loyalty_discount, 0);

  if v_coupon_type = 'fixed' then
    v_coupon_discount := least(v_coupon_value, v_remaining_subtotal);
  elsif v_coupon_type = 'percentage' then
    if v_coupon_value > 100 then
      raise exception 'Kupon yüzde değeri geçersiz.' using errcode = '22023';
    end if;
    v_coupon_discount := least(
      v_remaining_subtotal * v_coupon_value / 100,
      v_remaining_subtotal
    );
  else
    raise exception 'Kupon türü geçersiz.' using errcode = '22023';
  end if;

  if v_coupon_discount <= 0 then
    raise exception 'Bu sepet için kupon indirimi uygulanamıyor.' using errcode = '22023';
  end if;

  update public.orders
  set coupon_id = v_coupon_id,
      coupon_code_snapshot = v_code,
      coupon_discount = v_coupon_discount,
      total = total - v_coupon_discount
  where id = v_order_id;

  update public.coupons
  set usage_count = usage_count + 1
  where id = v_coupon_id;

  return v_order_id;
end;
$function$;

revoke all on function private.create_order_with_discounts_internal(
  uuid, text, text, text, text, text, text, text, jsonb, integer, text
) from public, anon;
grant execute on function private.create_order_with_discounts_internal(
  uuid, text, text, text, text, text, text, text, jsonb, integer, text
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
  p_coupon_code text default null
)
returns uuid
language sql
security invoker
set search_path = ''
as $function$
  select private.create_order_with_discounts_internal(
    p_business_id,
    p_fulfillment_type,
    p_customer_name,
    p_customer_phone,
    p_delivery_city,
    p_delivery_district,
    p_delivery_address,
    p_customer_note,
    p_items,
    p_redeem_points,
    p_coupon_code
  );
$function$;

revoke all on function public.create_order_with_discounts(
  uuid, text, text, text, text, text, text, text, jsonb, integer, text
) from public, anon;
grant execute on function public.create_order_with_discounts(
  uuid, text, text, text, text, text, text, text, jsonb, integer, text
) to authenticated;

create or replace function private.refund_redeemed_points_on_order_cancellation()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_wallet_id uuid;
begin
  if old.status not in ('cancelled', 'rejected')
     and new.status in ('cancelled', 'rejected') then
    if coalesce(new.loyalty_points_redeemed, 0) > 0 then
      select wallet.id
        into v_wallet_id
      from public.loyalty_wallets wallet
      where wallet.business_id = new.business_id
        and wallet.customer_id = new.customer_id
      for update;

      if found then
        update public.loyalty_wallets
        set points_balance = points_balance + new.loyalty_points_redeemed,
            updated_at = now()
        where id = v_wallet_id;

        insert into public.loyalty_transactions (
          wallet_id, order_id, transaction_type, points_delta, note
        )
        values (
          v_wallet_id,
          new.id,
          'adjust',
          new.loyalty_points_redeemed,
          'İptal edilen sipariş #' || new.order_number::text || ' için puan iadesi'
        );
      end if;
    end if;

    if new.coupon_id is not null then
      update public.coupons
      set usage_count = greatest(usage_count - 1, 0)
      where id = new.coupon_id;
    end if;
  end if;

  return new;
end;
$function$;

create or replace function private.award_loyalty_points_on_order_completion()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_points integer;
  v_wallet_id uuid;
  v_transaction_id uuid;
begin
  if old.status is distinct from 'completed' and new.status = 'completed' then
    select floor(greatest(new.subtotal - new.loyalty_discount - new.coupon_discount, 0) * settings.points_per_currency)::integer
      into v_points
    from public.business_loyalty_settings settings
    where settings.business_id = new.business_id
      and settings.is_enabled;

    if coalesce(v_points, 0) < 1 then
      return new;
    end if;

    insert into public.loyalty_wallets (business_id, customer_id)
    values (new.business_id, new.customer_id)
    on conflict (business_id, customer_id) do nothing;

    select wallet.id
      into v_wallet_id
    from public.loyalty_wallets wallet
    where wallet.business_id = new.business_id
      and wallet.customer_id = new.customer_id
    for update;

    insert into public.loyalty_transactions (
      wallet_id, order_id, transaction_type, points_delta, note
    )
    values (
      v_wallet_id, new.id, 'earn', v_points,
      'Tamamlanan sipariş #' || new.order_number::text
    )
    on conflict (order_id)
      where order_id is not null and transaction_type = 'earn'
      do nothing
    returning id into v_transaction_id;

    if v_transaction_id is not null then
      update public.loyalty_wallets
      set points_balance = points_balance + v_points,
          updated_at = now()
      where id = v_wallet_id;
    end if;
  end if;

  return new;
end;
$function$;

revoke all on function private.refund_redeemed_points_on_order_cancellation()
  from public, anon, authenticated;
revoke all on function private.award_loyalty_points_on_order_completion()
  from public, anon, authenticated;
