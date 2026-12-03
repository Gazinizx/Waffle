alter table public.products
  add column if not exists stock_quantity integer;

do $migration$
begin
  if not exists (
    select 1 from pg_constraint
    where conrelid = 'public.products'::regclass
      and conname = 'products_stock_quantity_nonnegative'
  ) then
    alter table public.products
      add constraint products_stock_quantity_nonnegative
      check (stock_quantity is null or stock_quantity >= 0);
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
  v_item record;
  v_stock integer;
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
  if v_code <> '' then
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
      v_coupon_discount := least(v_remaining_subtotal * v_coupon_value / 100, v_remaining_subtotal);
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
  end if;

  for v_item in
    select order_items.product_id, sum(order_items.quantity)::integer as quantity
    from public.order_items
    where order_items.order_id = v_order_id
      and order_items.product_id is not null
    group by order_items.product_id
    order by order_items.product_id
  loop
    select products.stock_quantity
      into v_stock
    from public.products
    where products.id = v_item.product_id
      and products.business_id = p_business_id
    for update;

    if v_stock is not null and v_stock < v_item.quantity then
      raise exception 'Ürün stoğu yetersiz. Sepetini güncelleyip tekrar dene.' using errcode = '22023';
    end if;

    if v_stock is not null then
      update public.products
      set stock_quantity = stock_quantity - v_item.quantity
      where id = v_item.product_id;
    end if;
  end loop;

  return v_order_id;
end;
$function$;

create or replace function private.refund_redeemed_points_on_order_cancellation()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_wallet_id uuid;
  v_item record;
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

    for v_item in
      select order_items.product_id, sum(order_items.quantity)::integer as quantity
      from public.order_items
      where order_items.order_id = new.id
        and order_items.product_id is not null
      group by order_items.product_id
    loop
      update public.products
      set stock_quantity = stock_quantity + v_item.quantity
      where id = v_item.product_id
        and stock_quantity is not null;
    end loop;
  end if;

  return new;
end;
$function$;
