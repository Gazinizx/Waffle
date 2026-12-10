revoke all on function public.create_order(
  uuid, text, text, text, text, text, text, text, jsonb
) from public, anon, authenticated;

revoke all on function public.create_order_with_loyalty(
  uuid, text, text, text, text, text, text, text, jsonb, integer
) from public, anon, authenticated;
