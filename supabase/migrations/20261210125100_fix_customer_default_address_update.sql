create or replace function public.set_customer_default_address(p_address_id uuid)
returns void
language plpgsql
security invoker
set search_path = ''
as $$
begin
  if not exists (
    select 1 from public.customer_addresses
    where id = p_address_id and user_id = (select auth.uid())
  ) then
    raise exception 'Address not found';
  end if;

  update public.customer_addresses
  set is_default = false, updated_at = now()
  where user_id = (select auth.uid()) and is_default;

  update public.customer_addresses
  set is_default = true, updated_at = now()
  where id = p_address_id and user_id = (select auth.uid());
end;
$$;
revoke all on function public.set_customer_default_address(uuid) from public, anon;
grant execute on function public.set_customer_default_address(uuid) to authenticated;
