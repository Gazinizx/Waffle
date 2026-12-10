revoke all on function private.create_order_internal(
  uuid, text, text, text, text, text, text, text, jsonb
) from public, anon, authenticated;

revoke all on function private.create_order_with_loyalty_internal(
  uuid, text, text, text, text, text, text, text, jsonb, integer
) from public, anon, authenticated;

revoke all on function private.create_order_with_discounts_internal(
  uuid, text, text, text, text, text, text, text, jsonb, integer, text
) from public, anon, authenticated;

-- The public checkout RPC delegates only to this guarded saved-address function.
revoke all on function private.create_order_with_saved_address_internal(
  uuid, text, text, text, text, text, text, text, jsonb, integer, text, uuid
) from public, anon;

grant execute on function private.create_order_with_saved_address_internal(
  uuid, text, text, text, text, text, text, text, jsonb, integer, text, uuid
) to authenticated;
