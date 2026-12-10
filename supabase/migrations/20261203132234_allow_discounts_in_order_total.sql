alter table public.orders drop constraint orders_check;

alter table public.orders
  add constraint orders_total_matches_discounts
  check (
    total = subtotal + delivery_fee - loyalty_discount - coupon_discount
    and total >= 0
  );
