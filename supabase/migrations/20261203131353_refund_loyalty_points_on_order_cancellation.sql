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
     and new.status in ('cancelled', 'rejected')
     and coalesce(new.loyalty_points_redeemed, 0) > 0 then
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

  return new;
end;
$function$;

revoke all on function private.refund_redeemed_points_on_order_cancellation()
  from public, anon, authenticated;

drop trigger if exists orders_refund_redeemed_points_on_cancellation on public.orders;
create trigger orders_refund_redeemed_points_on_cancellation
after update of status on public.orders
for each row
when (old.status is distinct from new.status)
execute function private.refund_redeemed_points_on_order_cancellation();
