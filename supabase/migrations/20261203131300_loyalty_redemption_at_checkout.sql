alter table public.orders
  add column if not exists loyalty_points_redeemed integer not null default 0,
  add column if not exists loyalty_discount numeric not null default 0;

do $migration$
begin
  if not exists (
    select 1 from pg_constraint
    where conrelid = 'public.orders'::regclass
      and conname = 'orders_loyalty_points_redeemed_nonnegative'
  ) then
    alter table public.orders
      add constraint orders_loyalty_points_redeemed_nonnegative
      check (loyalty_points_redeemed >= 0);
  end if;

  if not exists (
    select 1 from pg_constraint
    where conrelid = 'public.orders'::regclass
      and conname = 'orders_loyalty_discount_valid'
  ) then
    alter table public.orders
      add constraint orders_loyalty_discount_valid
      check (loyalty_discount >= 0 and loyalty_discount <= subtotal);
  end if;
end;
$migration$;

create or replace function private.create_order_with_loyalty_internal(
  p_business_id uuid,
  p_fulfillment_type text,
  p_customer_name text,
  p_customer_phone text,
  p_delivery_city text,
  p_delivery_district text,
  p_delivery_address text,
  p_customer_note text,
  p_items jsonb,
  p_redeem_points integer
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user_id uuid := auth.uid();
  v_order_id uuid;
  v_wallet_id uuid;
  v_points_balance integer;
  v_redemption_value numeric;
  v_points_to_redeem integer;
  v_discount numeric;
  v_subtotal numeric;
  v_order_number bigint;
begin
  if v_user_id is null then
    raise exception 'Giriş yapmalısın.' using errcode = '28000';
  end if;

  if coalesce(p_redeem_points, 0) < 0 or p_redeem_points > 1000000 then
    raise exception 'Kullanılacak puan miktarı geçersiz.' using errcode = '22023';
  end if;

  v_order_id := private.create_order_internal(
    p_business_id,
    p_fulfillment_type,
    p_customer_name,
    p_customer_phone,
    p_delivery_city,
    p_delivery_district,
    p_delivery_address,
    p_customer_note,
    p_items
  );

  if coalesce(p_redeem_points, 0) = 0 then
    return v_order_id;
  end if;

  select settings.redemption_value
    into v_redemption_value
  from public.business_loyalty_settings settings
  where settings.business_id = p_business_id
    and settings.is_enabled;

  if not found or coalesce(v_redemption_value, 0) <= 0 then
    raise exception 'Bu işletme şu anda puan kullanımını açmamış.' using errcode = '22023';
  end if;

  select wallet.id, wallet.points_balance
    into v_wallet_id, v_points_balance
  from public.loyalty_wallets wallet
  where wallet.business_id = p_business_id
    and wallet.customer_id = v_user_id
  for update;

  if not found or v_points_balance < p_redeem_points then
    raise exception 'Yeterli puanın bulunmuyor.' using errcode = '22023';
  end if;

  select orders.subtotal, orders.order_number
    into v_subtotal, v_order_number
  from public.orders
  where orders.id = v_order_id;

  v_points_to_redeem := least(
    p_redeem_points,
    floor(v_subtotal / v_redemption_value)::integer
  );

  if v_points_to_redeem < 1 then
    raise exception 'Bu sipariş tutarı puan kullanımı için yetersiz.' using errcode = '22023';
  end if;

  v_discount := v_points_to_redeem * v_redemption_value;

  update public.orders
  set loyalty_points_redeemed = v_points_to_redeem,
      loyalty_discount = v_discount,
      total = total - v_discount
  where id = v_order_id;

  update public.loyalty_wallets
  set points_balance = points_balance - v_points_to_redeem,
      updated_at = now()
  where id = v_wallet_id;

  insert into public.loyalty_transactions (
    wallet_id, order_id, transaction_type, points_delta, note
  )
  values (
    v_wallet_id,
    v_order_id,
    'redeem',
    -v_points_to_redeem,
    'Sipariş #' || v_order_number::text || ' için puan kullanımı'
  );

  return v_order_id;
end;
$function$;

revoke all on function private.create_order_with_loyalty_internal(
  uuid, text, text, text, text, text, text, text, jsonb, integer
) from public, anon;
grant execute on function private.create_order_with_loyalty_internal(
  uuid, text, text, text, text, text, text, text, jsonb, integer
) to authenticated;

create or replace function public.create_order_with_loyalty(
  p_business_id uuid,
  p_fulfillment_type text,
  p_customer_name text,
  p_customer_phone text,
  p_delivery_city text,
  p_delivery_district text,
  p_delivery_address text,
  p_customer_note text,
  p_items jsonb,
  p_redeem_points integer default 0
)
returns uuid
language sql
security invoker
set search_path = ''
as $function$
  select private.create_order_with_loyalty_internal(
    p_business_id,
    p_fulfillment_type,
    p_customer_name,
    p_customer_phone,
    p_delivery_city,
    p_delivery_district,
    p_delivery_address,
    p_customer_note,
    p_items,
    p_redeem_points
  );
$function$;

revoke all on function public.create_order_with_loyalty(
  uuid, text, text, text, text, text, text, text, jsonb, integer
) from public, anon;
grant execute on function public.create_order_with_loyalty(
  uuid, text, text, text, text, text, text, text, jsonb, integer
) to authenticated;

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
    select floor(greatest(new.subtotal - new.loyalty_discount, 0) * settings.points_per_currency)::integer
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

revoke all on function private.award_loyalty_points_on_order_completion()
  from public, anon, authenticated;
